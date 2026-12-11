#ifndef OPENMW_COMPONENTS_SCENEUTIL_POINTLIGHTSHADOWS_H
#define OPENMW_COMPONENTS_SCENEUTIL_POINTLIGHTSHADOWS_H

#include <array>
#include <atomic>
#include <cstdint>
#include <optional>
#include <vector>

#include <osg/Camera>
#include <osg/Texture2DArray>

#include "clusteredlighting.hpp"

namespace Settings
{
    struct ShadowsCategory;
}

namespace SceneUtil
{
    class LightManager;
    class LightSource;
    class MWShadowTechnique;

    class PointLightShadows : public osg::Referenced
    {
    public:
        static constexpr int DynamicSlots = 4;
        static constexpr int CarriedSlots = 2;
        static constexpr int DynamicArrayLayers = 6 * (DynamicSlots + CarriedSlots);
        static constexpr int TextureUnits = 2;
        static constexpr int FocusedTextureUnit = TextureUnits;
        static constexpr int MaxUpdatesPerFrame = 2;

        enum class Mode
        {
            Disabled,
            ExcludeHeldLights,
            All,
        };

        PointLightShadows(osg::Group& scene, MWShadowTechnique& shadowTechnique, unsigned int playerCasterMask,
            int textureUnit, int maxArrayLayers, bool highResolutionFocus, const Settings::ShadowsCategory& settings);
        ~PointLightShadows() override;

        // The renderer calls this with its draw and cull threads stopped.
        void setCasterMasks(unsigned int staticMask, unsigned int dynamicMask, unsigned int focusMask, bool player);
        // Returns true if the caster cameras were recreated.
        bool updateMapSettings(
            osg::Group& scene, MWShadowTechnique& shadowTechnique, const Settings::ShadowsCategory& settings);

        void invalidateStaticGeometry() { mStaticRevision.fetch_add(1, std::memory_order_relaxed); }
        void setMode(Mode mode) { mMode.store(mode, std::memory_order_relaxed); }
        static void markCarriedLight(LightSource& light, osg::Group& attachment);

        void cull(LightManager& scene, osgUtil::CullVisitor& visitor, osg::StateSet& receiver,
            const osg::RefMatrix* view, std::size_t frame, std::vector<PointLight>& lights);

    private:
        class Caster;

        struct Slot
        {
            std::array<std::array<osg::ref_ptr<osg::Camera>, 6>, 2> mCameras;
            std::array<osg::ref_ptr<osg::Camera>, 2> mFocusedCameras;
            int mLightId = -1;
            float mStrength = 0.f;
            double mLastUpdate = -1.0;
            osg::Vec3d mOrigin;
            float mFarPlane = 0.f;
            std::uint64_t mStaticRevision = 0;
            std::optional<osg::Matrixd> mFocusedProjection;
            bool mHasDepth = false;
        };

        struct Layer
        {
            osg::ref_ptr<Caster> mCaster;
            osg::ref_ptr<osg::Texture2DArray> mDepth;
            std::vector<Slot> mSlots;
        };

        Layer mStatic;
        Layer mDynamic;
        Layer mCarried;
        osg::ref_ptr<osg::Texture2DArray> mFocusedDepth;
        std::atomic<std::uint64_t> mStaticRevision{ 1 };
        std::atomic<Mode> mMode{ Mode::Disabled };
        double mLastFrameTime = -1.0;
        unsigned int mPlayerCasterMask;
        unsigned int mFocusCasterMask = 0;
        bool mPlayerShadows = false;
        int mTextureUnit;
        int mMaxArrayLayers;
        bool mHighResolutionFocus;
        float mDistance = 0.f;
        float mBias;
        float mNormalBias;
    };
}

#endif
