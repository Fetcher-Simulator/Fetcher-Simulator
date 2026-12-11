#include "pointlightshadows.hpp"

#include <algorithm>
#include <cmath>
#include <optional>
#include <utility>

#include <osg/BoundingBox>
#include <osg/FrameStamp>
#include <osg/NodeCallback>
#include <osg/NodeVisitor>
#include <osg/Stats>
#include <osgUtil/CullVisitor>

#include <components/settings/categories/shadows.hpp>

#include "lightmanager.hpp"
#include "mwshadowtechnique.hpp"
#include "util.hpp"

namespace
{
    constexpr int sDistanceLimitedStaticSlots = 12;
    constexpr int sUnlimitedStaticSlots = 128;
    constexpr int sUnlimitedStaticResolution = 256;
    constexpr std::size_t sPlayerShadowSlot = 0;
    constexpr float sHandoffFadeSeconds = 0.35f;
    constexpr double sMovingShadowRefreshSeconds = 0.075;
    constexpr double sFocusedShadowRefreshSeconds = 1.0 / 60.0;
    constexpr double sFreshShadowSeconds = 0.10;
    constexpr double sExpiredShadowSeconds = 0.24;

    float smoothUnit(float value)
    {
        return value * value * (3.f - 2.f * value);
    }

    float lightLuminance(const osg::Vec4& color)
    {
        return 0.2126f * color.r() + 0.7152f * color.g() + 0.0722f * color.b();
    }

    // OpenGL cube face order (+X, -X, +Y, -Y, +Z, -Z).
    const std::array<osg::Vec3d, 6> sFaceDirection{ {
        { 1, 0, 0 },
        { -1, 0, 0 },
        { 0, 1, 0 },
        { 0, -1, 0 },
        { 0, 0, 1 },
        { 0, 0, -1 },
    } };
    const std::array<osg::Vec3d, 6> sFaceUp{ {
        { 0, -1, 0 },
        { 0, -1, 0 },
        { 0, 0, 1 },
        { 0, 0, -1 },
        { 0, -1, 0 },
        { 0, -1, 0 },
    } };

    bool aimShadowAt(osg::Camera& camera, const osg::Vec3d& origin, double farPlane,
        const osg::BoundingSphere& target)
    {
        const osg::Vec3d center(target.center());
        osg::Vec3d direction = center - origin;
        const double distance = direction.normalize();
        const double extent = std::min(1.2 * target.radius() + 4.0, 0.95 * distance);
        if (extent <= target.radius() || distance - extent >= farPlane)
            return false;
        const double nearPlane = std::max(0.5, distance - extent);
        const double fieldOfView = osg::RadiansToDegrees(2.0 * std::asin(extent / distance));
        const osg::Vec3d up
            = std::abs(direction.z()) < 0.95 ? osg::Vec3d(0, 0, 1) : osg::Vec3d(0, 1, 0);
        camera.setProjectionMatrixAsPerspective(fieldOfView, 1.0, nearPlane, farPlane);
        camera.setViewMatrixAsLookAt(origin, center, up);
        return true;
    }

    class FocusCasterBounds : public osg::NodeVisitor
    {
    public:
        FocusCasterBounds(unsigned int sceneMask, unsigned int casterMask)
            : osg::NodeVisitor(TRAVERSE_ALL_CHILDREN)
            , mCasterMask(casterMask)
        {
            setTraversalMask(sceneMask | casterMask);
        }

        void apply(osg::Node& node) override
        {
            const auto mask = node.getNodeMask();
            if ((mask & mCasterMask) && !(mask & ~mCasterMask))
            {
                osg::BoundingSphere bound = node.getBound();
                if (bound.valid())
                {
                    const auto& path = getNodePath();
                    const osg::NodePath parents(path.begin(), path.end() - 1);
                    SceneUtil::transformBoundingSphere(osg::Matrixf(osg::computeLocalToWorld(parents)), bound);
                    mBounds.push_back(bound);
                }
                return;
            }
            traverse(node);
        }

        osg::BoundingSphere withinLight(const osg::Vec3d& origin, double radius) const
        {
            osg::BoundingSphere target;
            for (const auto& bound : mBounds)
                if (intersectsLight(bound, origin, radius))
                    target.expandBy(bound);
            return target;
        }

        void tightenProjection(osg::Camera& camera, const osg::Vec3d& origin, double farPlane) const
        {
            // Crop each axis independently so a wide group does not waste rows on empty space.
            osg::BoundingBoxd aperture;
            for (const auto& bound : mBounds)
            {
                if (!intersectsLight(bound, origin, farPlane))
                    continue;
                const osg::Vec3d center = osg::Vec3d(bound.center()) * camera.getViewMatrix();
                const double extent = 1.12 * bound.radius() + 4.0;
                const double nearest = -center.z() - extent;
                const double furthest = -center.z() + extent;
                if (nearest <= 0.5)
                    return;
                for (double depth : { nearest, furthest })
                {
                    aperture.expandBy(osg::Vec3d((center.x() - extent) / depth, (center.y() - extent) / depth, depth));
                    aperture.expandBy(osg::Vec3d((center.x() + extent) / depth, (center.y() + extent) / depth, depth));
                }
            }
            if (!aperture.valid() || aperture.zMin() >= farPlane)
                return;
            const double marginX = 0.06 * (aperture.xMax() - aperture.xMin());
            const double marginY = 0.06 * (aperture.yMax() - aperture.yMin());
            const double nearPlane = std::max(0.5, aperture.zMin() - 4.0);
            camera.setProjectionMatrixAsFrustum((aperture.xMin() - marginX) * nearPlane,
                (aperture.xMax() + marginX) * nearPlane, (aperture.yMin() - marginY) * nearPlane,
                (aperture.yMax() + marginY) * nearPlane, nearPlane, farPlane);
        }

    private:
        static bool intersectsLight(const osg::BoundingSphere& bound, const osg::Vec3d& origin, double radius)
        {
            const double reach = radius + bound.radius();
            return (osg::Vec3d(bound.center()) - origin).length2() < reach * reach;
        }

        unsigned int mCasterMask;
        std::vector<osg::BoundingSphere> mBounds;
    };

    class CarriedLightShadowCamera : public osg::Camera
    {
    public:
        int mLightId = -1;
        bool mSkippedEmitter = false;
    };

    class SkipOwnLightShadow : public osg::NodeCallback
    {
    public:
        explicit SkipOwnLightShadow(int lightId)
            : mLightId(lightId)
        {
        }

        void operator()(osg::Node* node, osg::NodeVisitor* visitor) override
        {
            auto* cull = visitor->asCullVisitor();
            auto* camera = cull ? dynamic_cast<CarriedLightShadowCamera*>(cull->getCurrentCamera()) : nullptr;
            if (camera && camera->mLightId == mLightId)
            {
                camera->mSkippedEmitter = true;
                return;
            }
            traverse(node, visitor);
        }

    private:
        int mLightId;
    };
}

namespace SceneUtil
{
    class PointLightShadows::Caster : public osg::NodeCallback
    {
    public:
        Caster(osg::Group& scene, osg::StateSet& shadowBin, unsigned int mask)
            : mScene(&scene)
            , mShadowBin(&shadowBin)
            , mMask(mask)
        {
        }

        void setMask(unsigned int mask) { mMask = mask; }

        void operator()(osg::Node*, osg::NodeVisitor* visitor) override
        {
            auto& cull = static_cast<osgUtil::CullVisitor&>(*visitor);
            const auto oldMask = cull.getTraversalMask();
            cull.setTraversalMask(oldMask & mMask);
            cull.pushStateSet(mShadowBin);
            // Bypass the light manager and the directional technique for the depth-only pass.
            mScene->osg::Group::traverse(cull);
            cull.popStateSet();
            cull.setTraversalMask(oldMask);
        }

    private:
        osg::observer_ptr<osg::Group> mScene;
        osg::ref_ptr<osg::StateSet> mShadowBin;
        unsigned int mMask;
    };

    void PointLightShadows::markCarriedLight(LightSource& light, osg::Group& attachment)
    {
        // Rank by the record's brightness. The controller still animates the visible flame every frame.
        light.setCarriedShadowLuminance(lightLuminance(light.getLight(0)->getDiffuse()));
        attachment.addCullCallback(new SkipOwnLightShadow(light.getId()));
    }

    PointLightShadows::PointLightShadows(osg::Group& scene, MWShadowTechnique& shadowTechnique,
        unsigned int playerCasterMask, int textureUnit, int maxArrayLayers, bool highResolutionFocus,
        const Settings::ShadowsCategory& settings)
        : mPlayerCasterMask(playerCasterMask)
        , mTextureUnit(textureUnit)
        , mMaxArrayLayers(maxArrayLayers)
        , mHighResolutionFocus(highResolutionFocus)
        , mBias(settings.mPointLightShadowBias)
        , mNormalBias(settings.mPointLightShadowNormalBias)
    {
        updateMapSettings(scene, shadowTechnique, settings);
    }

    bool PointLightShadows::updateMapSettings(
        osg::Group& scene, MWShadowTechnique& shadowTechnique, const Settings::ShadowsCategory& settings)
    {
        const int resolution = settings.mPointLightShadowResolution;
        const bool wasUnlimited = mDistance == 0.f;
        mDistance = settings.mPointLightShadowDistance;
        const bool unlimited = mDistance == 0.f;
        if (mDynamic.mDepth && mDynamic.mDepth->getTextureWidth() == resolution && wasUnlimited == unlimited)
            return false;

        mStatic = {};
        mDynamic = {};
        mCarried = {};
        mFocusedDepth = nullptr;
        mLastFrameTime = -1.0;

        auto caster = shadowTechnique.createPointLightCasterStateSet();
        auto shadowBin = shadowTechnique.getOrCreateShadowsBinStateSet();
        const auto createDepth = [](int resolution, int layers) {
            osg::ref_ptr<osg::Texture2DArray> depth = new osg::Texture2DArray;
            depth->setTextureSize(resolution, resolution, layers);
            depth->setInternalFormat(GL_DEPTH_COMPONENT24);
            depth->setSourceFormat(GL_DEPTH_COMPONENT);
            depth->setSourceType(GL_UNSIGNED_INT);
            depth->setFilter(osg::Texture::MIN_FILTER, osg::Texture::LINEAR);
            depth->setFilter(osg::Texture::MAG_FILTER, osg::Texture::LINEAR);
            depth->setWrap(osg::Texture::WRAP_S, osg::Texture::CLAMP_TO_EDGE);
            depth->setWrap(osg::Texture::WRAP_T, osg::Texture::CLAMP_TO_EDGE);
            depth->setShadowComparison(true);
            depth->setShadowCompareFunc(osg::Texture::LEQUAL);
            return depth;
        };
        const auto createCamera = [&](std::string name, osg::Texture2DArray* depth, int layer, int resolution,
                                      Caster* callback, bool carried = false) {
            osg::ref_ptr<osg::Camera> camera = carried ? new CarriedLightShadowCamera : new osg::Camera;
            camera->setName(std::move(name));
            camera->setReferenceFrame(osg::Camera::ABSOLUTE_RF_INHERIT_VIEWPOINT);
            camera->setRenderOrder(osg::Camera::PRE_RENDER, -10);
            camera->setRenderTargetImplementation(osg::Camera::FRAME_BUFFER_OBJECT);
            camera->setImplicitBufferAttachmentMask(0, 0);
            camera->setDrawBuffer(GL_NONE);
            camera->setReadBuffer(GL_NONE);
            camera->setClearMask(GL_DEPTH_BUFFER_BIT);
            camera->setClearDepth(1.0);
            camera->setComputeNearFarMode(osg::Camera::DO_NOT_COMPUTE_NEAR_FAR);
            camera->setCullingMode(osg::CullSettings::VIEW_FRUSTUM_CULLING);
            camera->setStateSet(new osg::StateSet(*caster));
            camera->setViewport(0, 0, resolution, resolution);
            camera->setCullCallback(callback);
            camera->attach(osg::Camera::DEPTH_BUFFER, depth, 0, layer);
            return camera;
        };
        const auto createLayer = [&](Layer& layer, int slotCount, int resolution, int slotOffset = 0) {
            layer.mSlots.resize(slotCount);

            const bool carried = &layer == &mCarried;
            layer.mCaster = new Caster(scene, *shadowBin, 0);
            osg::ref_ptr<Caster> playerCallback;
            if (&layer == &mDynamic)
                playerCallback = new Caster(scene, *shadowBin, mPlayerCasterMask);
            for (unsigned int slot = 0; slot < layer.mSlots.size(); ++slot)
            {
                const bool playerOnly = slot == sPlayerShadowSlot && playerCallback;
                for (auto& cameras : layer.mSlots[slot].mCameras)
                {
                    const auto faceCount = playerOnly ? 1u : static_cast<unsigned int>(cameras.size());
                    for (unsigned int face = 0; face < faceCount; ++face)
                        cameras[face] = createCamera("Point light shadow face " + std::to_string(face), layer.mDepth,
                            6 * (slotOffset + slot) + face, resolution,
                            playerOnly ? playerCallback.get() : layer.mCaster.get(), carried);
                }
            }
        };
        // Without a distance cutoff, keep more fixtures resident so distant receivers are
        // shadowed before the player reaches them. The larger cache uses at most 192 MiB of depth storage.
        const int staticSlots
            = std::min(mMaxArrayLayers / 6, unlimited ? sUnlimitedStaticSlots : sDistanceLimitedStaticSlots);
        const int staticResolution = std::min(resolution, unlimited ? sUnlimitedStaticResolution : 384);
        mStatic.mDepth = createDepth(staticResolution, 6 * staticSlots);
        mDynamic.mDepth = createDepth(resolution, DynamicArrayLayers);
        mCarried.mDepth = mDynamic.mDepth;
        createLayer(mStatic, staticSlots, staticResolution);
        createLayer(mDynamic, DynamicSlots, resolution);
        createLayer(mCarried, CarriedSlots, resolution, DynamicSlots);
        if (mHighResolutionFocus)
        {
            const int focusResolution = std::min(3 * resolution, 2048);
            mFocusedDepth = createDepth(focusResolution, DynamicSlots - 1);
            for (int slot = 1; slot < DynamicSlots; ++slot)
                for (auto& camera : mDynamic.mSlots[slot].mFocusedCameras)
                    camera = createCamera(
                        "Focused point light shadow", mFocusedDepth, slot - 1, focusResolution, mDynamic.mCaster.get());
        }
        return true;
    }

    PointLightShadows::~PointLightShadows() = default;

    void PointLightShadows::setCasterMasks(
        unsigned int staticMask, unsigned int dynamicMask, unsigned int focusMask, bool player)
    {
        mStatic.mCaster->setMask(staticMask);
        mDynamic.mCaster->setMask(dynamicMask);
        mCarried.mCaster->setMask(staticMask | dynamicMask);
        mFocusCasterMask = focusMask;
        mPlayerShadows = player;

        // A cached map may still contain casters that the user just switched off.
        for (auto* layer : { &mStatic, &mDynamic, &mCarried })
            for (auto& slot : layer->mSlots)
            {
                slot.mHasDepth = false;
                slot.mLastUpdate = -1.0;
                slot.mFocusedProjection.reset();
            }
    }

    void PointLightShadows::cull(LightManager& scene, osgUtil::CullVisitor& visitor, osg::StateSet& receiver,
        const osg::RefMatrix* view, std::size_t frame, std::vector<PointLight>& lights)
    {
        const Mode mode = mMode.load(std::memory_order_relaxed);
        if (auto* stats = visitor.getCurrentCamera()->getStats())
            stats->setAttribute(static_cast<unsigned int>(frame), "Point shadows enabled", mode != Mode::Disabled);
        if (mode == Mode::Disabled)
        {
            // The clustered lights are rebuilt each frame, but the player shadow uniform is cached.
            receiver.getOrCreateUniform("omw_PlayerPointShadow", osg::Uniform::FLOAT_VEC2)->set(osg::Vec2f(-1.f, 0.f));
            return;
        }

        struct Candidate
        {
            int mLightId;
            int mIndex;
            float mScore;
            float mPlayerContribution;
            float mRangeStrength;
            osg::Vec3d mOrigin;
            float mFarPlane;
            bool mFocusMoving;
            bool mCarried;
        };
        osg::BoundingSphere player;
        for (unsigned int child = 0; mPlayerShadows && child < scene.getNumChildren(); ++child)
        {
            const auto* node = scene.getChild(child);
            if (node->getNodeMask() == mPlayerCasterMask)
            {
                player = node->getBound();
                break;
            }
        }
        const auto& bounds = scene.getLightsInViewSpace(&visitor, view, frame);
        std::vector<Candidate> candidates;
        candidates.reserve(bounds.size());
        int index = -1;
        for (const auto& bound : bounds)
        {
            if (!bound.mCulled)
                ++index; // Identical ordering to the clustered point-light SSBO.
            const osg::Light& light = *bound.mLightSource->getLight(frame);
            const osg::Vec4 color = light.getDiffuse();
            const float radius = bound.mLightSource->getRadius() * scene.getPointLightRadiusMultiplier();
            const float distance = bound.mViewBound.center().length();
            float strength = 1.f;
            if (mDistance > 0.f)
            {
                const float distanceToLitVolume = std::max(0.f, distance - std::min(radius * 0.35f, mDistance));
                strength = smoothUnit(std::clamp((mDistance - distanceToLitVolume) / (mDistance * 0.3f), 0.f, 1.f));
            }
            const auto carriedLuminance = bound.mLightSource->getCarriedShadowLuminance();
            const bool carried = carriedLuminance.has_value();
            // The light still illuminates the scene through the clustered lighting buffer.
            if (carried && mode == Mode::ExcludeHeldLights)
                continue;
            const float luminance = carriedLuminance.value_or(lightLuminance(color));
            if (radius <= 2.f || strength <= 0.f || std::min({ color.r(), color.g(), color.b() }) < 0.f
                || luminance <= 0.f)
                continue;

            // Rank by estimated direct contribution so an individual diffuser sample rarely takes a slot.
            const float sampleDistance = std::max(distance, 0.2f * radius);
            const auto falloff = [&](float d) {
                return std::max(light.getConstantAttenuation() + light.getLinearAttenuation() * d
                        + light.getQuadraticAttenuation() * d * d,
                    0.1f);
            };
            const auto& position = light.getPosition();
            const osg::Vec3f origin(position.x(), position.y(), position.z());
            float playerContribution = 0.f;
            if (player.valid())
            {
                const float playerDistance = (origin - player.center()).length();
                // A light carried on the body should not become its own key light.
                if (playerDistance > player.radius() + 16.f && playerDistance < radius)
                {
                    const float edge = std::clamp((playerDistance / radius - 0.75f) / 0.25f, 0.f, 1.f);
                    playerContribution = luminance * (1.f - edge * edge * edge * edge) / falloff(playerDistance);
                }
            }
            candidates.push_back({ bound.mLightSource->getId(), bound.mCulled ? -1 : index,
                falloff(sampleDistance) / (luminance * strength), playerContribution, strength, osg::Vec3d(origin),
                radius, !carried && bound.mLightSource->isWideBulb(), carried });
        }

        const double frameTime = visitor.getFrameStamp()->getReferenceTime();
        const float fadeStep = mLastFrameTime < 0.0
            ? 0.f
            : static_cast<float>(std::clamp(frameTime - mLastFrameTime, 0.0, 0.05)) / sHandoffFadeSeconds;
        mLastFrameTime = frameTime;
        const auto revision = mStaticRevision.load(std::memory_order_relaxed);

        struct Work
        {
            std::array<const Candidate*, sUnlimitedStaticSlots> mActive{};
            std::array<std::size_t, sUnlimitedStaticSlots> mRefresh{};
            std::size_t mCount = 0;
            unsigned int mUnrendered = 0;
            unsigned int mGeometryDirty = 0;
            unsigned int mLightChanged = 0;
        };
        const auto schedule = [&](Layer& layer) {
            Work work;
            const bool persistent = &layer == &mStatic;
            const bool carried = &layer == &mCarried;
            const bool hasPlayerSlot = &layer == &mDynamic;
            auto firstRankedSlot = layer.mSlots.begin();
            if (hasPlayerSlot)
            {
                // Give the local player one shadow caster. The other slots still cast moving
                // props and remote actors. Choose at the player's position, independent of camera zoom.
                auto& slot = layer.mSlots[sPlayerShadowSlot];
                const Candidate* current = nullptr;
                const Candidate* preferred = nullptr;
                float best = 0.f;
                for (const auto& candidate : candidates)
                {
                    const bool resident = slot.mLightId == candidate.mLightId;
                    if (resident)
                        current = &candidate;
                    const float contribution = candidate.mPlayerContribution * (resident ? 1.65f : 1.f);
                    if (contribution > best
                        || (preferred && contribution == best && candidate.mLightId < preferred->mLightId))
                    {
                        best = contribution;
                        preferred = &candidate;
                    }
                }
                if (current && current != preferred)
                {
                    slot.mStrength = std::max(0.f, slot.mStrength - fadeStep);
                    if (slot.mStrength <= 0.f)
                        current = nullptr;
                }
                if (!current)
                {
                    slot.mLightId = preferred ? preferred->mLightId : -1;
                    slot.mLastUpdate = -1.0;
                    slot.mStrength = 0.f;
                    current = preferred;
                }
                else if (current == preferred && slot.mLastUpdate >= 0.0)
                    slot.mStrength = std::min(1.f, slot.mStrength + fadeStep);
                work.mActive[sPlayerShadowSlot] = current;
                ++firstRankedSlot;
            }

            std::vector<std::pair<float, const Candidate*>> ranked;
            ranked.reserve(candidates.size());
            for (const auto& candidate : candidates)
            {
                if (candidate.mCarried != carried || (!persistent && candidate.mIndex < 0))
                    continue;
                const auto slot = std::find_if(firstRankedSlot, layer.mSlots.end(),
                    [&](const Slot& slot) { return slot.mLightId == candidate.mLightId; });
                if (slot != layer.mSlots.end())
                    work.mActive[slot - layer.mSlots.begin()] = &candidate;
                const float residentBias = slot == layer.mSlots.end() ? 1.f : (persistent ? 0.65f : 0.78f);
                // Architecture can warm just outside the view. Its priority does not depend on camera yaw.
                ranked.emplace_back(candidate.mScore * residentBias, &candidate);
            }
            const auto rankCapacity = static_cast<std::size_t>(layer.mSlots.end() - firstRankedSlot);
            const auto selectedEnd = ranked.begin() + std::min(ranked.size(), rankCapacity);
            std::partial_sort(ranked.begin(), selectedEnd, ranked.end(), [](const auto& a, const auto& b) {
                if (a.first != b.first)
                    return a.first < b.first;
                return a.second->mLightId < b.second->mLightId;
            });

            for (auto it = firstRankedSlot; it != layer.mSlots.end(); ++it)
            {
                auto& slot = *it;
                const auto i = static_cast<std::size_t>(it - layer.mSlots.begin());
                if (slot.mLightId < 0)
                    continue;
                const bool selected = std::any_of(
                    ranked.begin(), selectedEnd, [&](const auto& item) { return item.second == work.mActive[i]; });
                // Start the incoming static fade only after there is depth to sample.
                // A queued map may take several frames to reach the render budget.
                if (!selected || !persistent || slot.mLastUpdate >= 0.0)
                    slot.mStrength = std::clamp(slot.mStrength + (selected ? fadeStep : -fadeStep), 0.f, 1.f);
                if (!selected && slot.mStrength <= 0.f)
                {
                    slot.mLightId = -1;
                    slot.mLastUpdate = -1.0;
                    work.mActive[i] = nullptr;
                }
            }
            // The same light can have both a player-only map and an object map.
            const auto firstRankedCaster = work.mActive.begin() + (firstRankedSlot - layer.mSlots.begin());
            for (auto it = ranked.begin(); it != selectedEnd; ++it)
            {
                const auto* candidate = it->second;
                if (std::find(firstRankedCaster, work.mActive.end(), candidate) != work.mActive.end())
                    continue;
                const auto slot = std::find_if(
                    firstRankedSlot, layer.mSlots.end(), [](const Slot& slot) { return slot.mLightId < 0; });
                if (slot == layer.mSlots.end())
                    break;
                slot->mLightId = candidate->mLightId;
                work.mActive[slot - layer.mSlots.begin()] = candidate;
            }

            for (std::size_t i = 0; i < layer.mSlots.size(); ++i)
            {
                const auto* candidate = work.mActive[i];
                const auto& slot = layer.mSlots[i];
                if (!candidate)
                    continue;
                const bool unrendered = slot.mLastUpdate < 0.0;
                const bool geometryDirty = !unrendered && slot.mStaticRevision != revision;
                const bool lightChanged = !unrendered
                    && (slot.mFarPlane != candidate->mFarPlane || (slot.mOrigin - candidate->mOrigin).length2() > 1.0);
                work.mUnrendered += unrendered;
                work.mGeometryDirty += geometryDirty;
                work.mLightChanged += lightChanged;
                // The wide bulb uses a focused map for NPCs and props at up to 60 updates per second.
                const bool movingDue = !persistent
                    && (!candidate->mFocusMoving || (hasPlayerSlot && i == sPlayerShadowSlot)
                        || frameTime - slot.mLastUpdate >= sFocusedShadowRefreshSeconds);
                if (movingDue || unrendered || geometryDirty || lightChanged)
                    work.mRefresh[work.mCount++] = i;
            }
            const auto priority = [&](std::size_t i) {
                const auto& slot = layer.mSlots[i];
                const auto& candidate = *work.mActive[i];
                const bool moved = (slot.mOrigin - candidate.mOrigin).length2() > 1.0;
                return slot.mLastUpdate - (moved ? 0.035 : 0.0);
            };
            std::sort(work.mRefresh.begin(), work.mRefresh.begin() + work.mCount, [&](std::size_t a, std::size_t b) {
                if (hasPlayerSlot && (a == sPlayerShadowSlot || b == sPlayerShadowSlot))
                    return a == sPlayerShadowSlot && b != sPlayerShadowSlot;
                if (persistent)
                {
                    const bool visibleA = work.mActive[a]->mIndex >= 0;
                    const bool visibleB = work.mActive[b]->mIndex >= 0;
                    if (visibleA != visibleB)
                        return visibleA;
                }
                if (priority(a) != priority(b))
                    return priority(a) < priority(b);
                return work.mActive[a]->mScore < work.mActive[b]->mScore;
            });
            return work;
        };
        const auto staticWork = schedule(mStatic);
        const auto dynamicWork = schedule(mDynamic);
        const auto carriedWork = schedule(mCarried);
        // When the player map is first in line, let an aging object map use the other update before it fades.
        const bool objectsDue = dynamicWork.mCount > 1 && dynamicWork.mRefresh.front() == sPlayerShadowSlot
            && std::any_of(dynamicWork.mRefresh.begin() + 1, dynamicWork.mRefresh.begin() + dynamicWork.mCount,
                [&](std::size_t i) {
                    const double lastUpdate = mDynamic.mSlots[i].mLastUpdate;
                    return lastUpdate < 0.0 || frameTime - lastUpdate >= sMovingShadowRefreshSeconds;
                });
        const std::size_t reservedDynamic
            = std::min(dynamicWork.mCount, objectsDue ? std::size_t{ 2 } : std::size_t{ 1 });
        const auto staticUpdates = std::min(staticWork.mCount, MaxUpdatesPerFrame - reservedDynamic);
        const auto dynamicUpdates = std::min(dynamicWork.mCount, MaxUpdatesPerFrame - staticUpdates);

        std::optional<osg::Matrixd> playerViewProjection;
        std::optional<FocusCasterBounds> casterBounds;
        unsigned int carriedEmitterExclusions = 0;
        const auto render = [&](Layer& layer, const Work& work, std::size_t updates) {
            for (std::size_t update = 0; update < updates; ++update)
            {
                const auto i = work.mRefresh[update];
                auto& slot = layer.mSlots[i];
                const auto& candidate = *work.mActive[i];
                const auto& origin = candidate.mOrigin;
                const float farPlane = candidate.mFarPlane;
                const auto& cameras = slot.mCameras[frame % 2];
                const bool moving = &layer == &mDynamic;
                const bool carried = &layer == &mCarried;
                slot.mHasDepth = false;
                slot.mFocusedProjection.reset();
                if (moving && i == sPlayerShadowSlot)
                {
                    auto& camera = *cameras.front();
                    if (candidate.mPlayerContribution <= 0.f || !aimShadowAt(camera, origin, farPlane, player))
                    {
                        slot.mLastUpdate = -1.0;
                        continue;
                    }
                    playerViewProjection = camera.getViewMatrix() * camera.getProjectionMatrix();
                    camera.accept(visitor);
                    slot.mHasDepth = true;
                }
                else
                {
                    osg::BoundingSphere target;
                    const bool focus = moving && candidate.mFocusMoving;
                    if (focus)
                    {
                        if (!casterBounds)
                        {
                            casterBounds.emplace(scene.getNodeMask(), mFocusCasterMask);
                            scene.accept(*casterBounds);
                        }
                        target = casterBounds->withinLight(origin, farPlane);
                    }
                    auto& camera = focus && mFocusedDepth ? *slot.mFocusedCameras[frame % 2] : *cameras.front();
                    if (focus && target.valid() && aimShadowAt(camera, origin, farPlane, target))
                    {
                        casterBounds->tightenProjection(camera, origin, farPlane);
                        slot.mFocusedProjection = camera.getViewMatrix() * camera.getProjectionMatrix();
                        camera.accept(visitor);
                        slot.mHasDepth = true;
                    }
                    else if (!focus || target.valid())
                    {
                        const float nearPlane = std::max(0.5f, farPlane / 2048.f);
                        const osg::Matrixd projection = osg::Matrixd::perspective(90.0, 1.0, nearPlane, farPlane);
                        for (std::size_t face = 0; face < cameras.size(); ++face)
                        {
                            auto& cubeFace = *cameras[face];
                            auto* carriedFace = carried ? static_cast<CarriedLightShadowCamera*>(&cubeFace) : nullptr;
                            if (carriedFace)
                            {
                                carriedFace->mLightId = candidate.mLightId;
                                carriedFace->mSkippedEmitter = false;
                            }
                            cubeFace.setProjectionMatrix(projection);
                            cubeFace.setViewMatrixAsLookAt(origin, origin + sFaceDirection[face], sFaceUp[face]);
                            cubeFace.accept(visitor);
                            if (carriedFace && carriedFace->mSkippedEmitter)
                                ++carriedEmitterExclusions;
                        }
                        slot.mHasDepth = true;
                    }
                }
                slot.mOrigin = origin;
                slot.mFarPlane = farPlane;
                slot.mLastUpdate = frameTime;
                slot.mStaticRevision = revision;
            }
        };
        render(mStatic, staticWork, staticUpdates);
        render(mDynamic, dynamicWork, dynamicUpdates);
        // One cubemap per selected carried light, with architecture and actors drawn at the current flame position.
        render(mCarried, carriedWork, carriedWork.mCount);

        bool focusedVisible = false;
        const auto bind = [&](const Layer& layer, const Work& work) {
            const bool persistent = &layer == &mStatic;
            const bool carried = &layer == &mCarried;
            const bool hasPlayerSlot = &layer == &mDynamic;
            const int channel = persistent ? 0 : 1;
            unsigned int visible = 0;
            osg::Vec2f playerShadow(-1.f, 0.f);
            for (std::size_t i = 0; i < layer.mSlots.size(); ++i)
            {
                const auto* candidate = work.mActive[i];
                const auto& slot = layer.mSlots[i];
                // A geometry edit queues a redraw. The last completed map remains usable until
                // the redraw is submitted, so a dirty revision cannot drop a wall of shadows at once.
                if (!candidate || candidate->mIndex < 0 || !slot.mHasDepth || slot.mLastUpdate < 0.0 || slot.mStrength <= 0.f
                    || slot.mFarPlane != candidate->mFarPlane || (carried && slot.mLastUpdate != frameTime))
                    continue;
                const double age = frameTime - slot.mLastUpdate;
                const float freshness = persistent ? 1.f
                                                   : 1.f
                        - smoothUnit(static_cast<float>(std::clamp(
                            (age - sFreshShadowSeconds) / (sExpiredShadowSeconds - sFreshShadowSeconds), 0.0, 1.0)));
                const float positionMatch = 1.f
                    - smoothUnit(static_cast<float>(
                        std::clamp(((candidate->mOrigin - slot.mOrigin).length() - 2.0) / 10.0, 0.0, 1.0)));
                const float strength
                    = smoothUnit(slot.mStrength) * candidate->mRangeStrength * freshness * positionMatch;
                if (strength <= 0.f)
                    continue;
                if (hasPlayerSlot && i == sPlayerShadowSlot)
                {
                    if (!playerViewProjection)
                        continue;
                    playerShadow.set(static_cast<float>(candidate->mIndex), strength);
                }
                else
                {
                    auto& shadows = lights[candidate->mIndex].mShadows;
                    shadows[channel] = static_cast<float>(i + (carried ? DynamicSlots : 0));
                    if (hasPlayerSlot && slot.mFocusedProjection)
                    {
                        focusedVisible = true;
                        // A negative dynamic slot selects its focused layer instead of cube faces.
                        shadows[channel] = -shadows[channel];
                        receiver.getOrCreateUniform("omw_FocusedPointShadowProjection", osg::Uniform::FLOAT_MAT4,
                            DynamicSlots - 1)
                            ->setElement(static_cast<unsigned int>(i - 1),
                                osg::Matrixf(osg::Matrixd::inverse(*view) * *slot.mFocusedProjection));
                    }
                    shadows[channel + 2] = strength;
                }
                ++visible;
            }
            if (hasPlayerSlot)
            {
                receiver.getOrCreateUniform("omw_PlayerPointShadow", osg::Uniform::FLOAT_VEC2)->set(playerShadow);
                if (playerShadow.y() > 0.f)
                    receiver.getOrCreateUniform("omw_PlayerPointShadowProjection", osg::Uniform::FLOAT_MAT4)
                        ->set(osg::Matrixf(osg::Matrixd::inverse(*view) * *playerViewProjection));
            }
            if (visible)
                receiver.setTextureAttribute(mTextureUnit + channel, layer.mDepth, osg::StateAttribute::ON);
            return visible;
        };
        const auto staticVisible = bind(mStatic, staticWork);
        const auto dynamicVisible = bind(mDynamic, dynamicWork);
        const auto carriedVisible = bind(mCarried, carriedWork);
        if (staticVisible || dynamicVisible || carriedVisible)
        {
            if (focusedVisible && mFocusedDepth)
                receiver.setTextureAttribute(mTextureUnit + FocusedTextureUnit, mFocusedDepth, osg::StateAttribute::ON);
            receiver.getOrCreateUniform("omw_PointShadowViewToWorld", osg::Uniform::FLOAT_MAT4)
                ->set(osg::Matrixf(osg::Matrixd::inverse(*view)));
            receiver.getOrCreateUniform("omw_PointShadowBias", osg::Uniform::FLOAT_VEC2)
                ->set(osg::Vec2f(mBias, mNormalBias));
        }
        if (auto* stats = visitor.getCurrentCamera()->getStats())
        {
            const auto statFrame = static_cast<unsigned int>(frame);
            stats->setAttribute(statFrame, "Point shadow faces",
                static_cast<double>(6 * (staticUpdates + dynamicUpdates + carriedWork.mCount)));
            stats->setAttribute(statFrame, "Point shadow static faces", static_cast<double>(6 * staticUpdates));
            stats->setAttribute(statFrame, "Point shadow dynamic faces", static_cast<double>(6 * dynamicUpdates));
            stats->setAttribute(statFrame, "Point shadow cached lights", staticVisible);
            stats->setAttribute(statFrame, "Point shadow moving lights", dynamicVisible);
            stats->setAttribute(statFrame, "Point shadow carried lights", carriedVisible);
            stats->setAttribute(statFrame, "Point shadow carried faces", static_cast<double>(6 * carriedWork.mCount));
            stats->setAttribute(statFrame, "Point shadow carried emitter exclusions", carriedEmitterExclusions);
            stats->setAttribute(statFrame, "Point shadow player light", mDynamic.mSlots[sPlayerShadowSlot].mLightId);
            const auto resident = std::count_if(
                mStatic.mSlots.begin(), mStatic.mSlots.end(), [](const Slot& slot) { return slot.mLastUpdate >= 0.0; });
            stats->setAttribute(statFrame, "Point shadow static resident", static_cast<double>(resident));
            stats->setAttribute(statFrame, "Point shadow static unrendered", staticWork.mUnrendered);
            stats->setAttribute(statFrame, "Point shadow static geometry dirty", staticWork.mGeometryDirty);
            stats->setAttribute(statFrame, "Point shadow static light changed", staticWork.mLightChanged);
        }
    }
}
