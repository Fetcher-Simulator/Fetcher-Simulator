#include "shadow.hpp"

#include <algorithm>
#include <cmath>
#include <iomanip>
#include <limits>
#include <sstream>

#include <osgShadow/ShadowSettings>
#include <osgShadow/ShadowedScene>

#include <components/debug/debuglog.hpp>
#include <components/misc/strings/algorithm.hpp>
#include <components/settings/categories/shadows.hpp>
#include <components/stereo/stereomanager.hpp>

#include "glextensions.hpp"
#include "mwshadowtechnique.hpp"

namespace
{
    bool parseRegionalShadowFocus(
        const std::string& value, std::string& cell, std::array<osg::BoundingBoxd, 2>& bounds)
    {
        if (value.empty())
            return true;

        std::istringstream input(value);
        input.imbue(std::locale::classic());
        input >> std::quoted(cell) >> std::ws;
        for (auto& box : bounds)
        {
            if (!input || input.eof())
                break;
            osg::Vec3d min, max;
            if (!(input >> min.x() >> min.y() >> min.z() >> max.x() >> max.y() >> max.z())
                || !std::isfinite(min.x()) || !std::isfinite(min.y()) || !std::isfinite(min.z())
                || !std::isfinite(max.x()) || !std::isfinite(max.y()) || !std::isfinite(max.z()) || min.x() >= max.x()
                || min.y() >= max.y() || min.z() >= max.z())
                return false;
            box.set(min, max);
            if (!input.eof())
                input >> std::ws;
        }
        return !input.fail() && input.eof() && !cell.empty() && bounds.front().valid();
    }

    bool parseRegionalShadowPolygonOffset(const std::string& value, std::string& cell, std::array<float, 2>& offset)
    {
        if (value.empty())
            return true;

        std::istringstream input(value);
        input.imbue(std::locale::classic());
        if (!(input >> std::quoted(cell) >> offset[0] >> offset[1]))
            return false;
        if (!input.eof())
            input >> std::ws;
        return !input.fail() && input.eof() && !cell.empty() && std::isfinite(offset[0]) && std::isfinite(offset[1]);
    }
}

namespace SceneUtil
{
    using namespace osgShadow;

    ShadowManager* ShadowManager::sInstance = nullptr;

    const ShadowManager& ShadowManager::instance()
    {
        if (sInstance)
            return *sInstance;
        else
            throw std::logic_error("No ShadowManager exists yet");
    }

    bool ShadowManager::isValidRegionalShadowFocus(std::string_view value)
    {
        std::string cell;
        std::array<osg::BoundingBoxd, 2> bounds;
        return parseRegionalShadowFocus(std::string(value), cell, bounds);
    }

    bool ShadowManager::isValidRegionalShadowPolygonOffset(std::string_view value)
    {
        std::string cell;
        std::array<float, 2> offset{};
        return parseRegionalShadowPolygonOffset(std::string(value), cell, offset);
    }

    void ShadowManager::setupShadowSettings(const Settings::ShadowsCategory& settings, int baseTextureUnit)
    {
        mShadowSettings->setLightNum(0);
        mShadowSettings->setReceivesShadowTraversalMask(~0u);

        mShadowSettings->setNumShadowMapsPerLight(settings.mNumberOfShadowMaps);
        mShadowSettings->setBaseShadowTextureUnit(baseTextureUnit);

        mShadowSettings->setMinimumShadowMapNearFarRatio(settings.mMinimumLispsmNearFarRatio);

        const std::string& computeSceneBounds = settings.mComputeSceneBounds;
        if (Misc::StringUtils::ciEqual(computeSceneBounds, "primitives"))
            mShadowSettings->setComputeNearFarModeOverride(osg::CullSettings::COMPUTE_NEAR_FAR_USING_PRIMITIVES);
        else if (Misc::StringUtils::ciEqual(computeSceneBounds, "bounds"))
            mShadowSettings->setComputeNearFarModeOverride(osg::CullSettings::COMPUTE_NEAR_FAR_USING_BOUNDING_VOLUMES);

        updateMapSettings(settings);

        mRegionalShadowCell.clear();
        mRegionalShadowBounds = {};
        if (!parseRegionalShadowFocus(
                settings.mRegionalShadowFocus.get(), mRegionalShadowCell, mRegionalShadowBounds))
        {
            mRegionalShadowCell.clear();
            mRegionalShadowBounds = {};
            Log(Debug::Warning) << "Invalid [Shadows] regional shadow focus";
        }

        mDefaultPolygonOffset = { settings.mPolygonOffsetFactor, settings.mPolygonOffsetUnits };
        mRegionalPolygonOffsetCell.clear();
        if (!parseRegionalShadowPolygonOffset(
                settings.mRegionalShadowPolygonOffset.get(), mRegionalPolygonOffsetCell, mRegionalPolygonOffset))
        {
            mRegionalPolygonOffsetCell.clear();
            Log(Debug::Warning) << "Invalid [Shadows] regional shadow polygon offset";
        }
        mShadowTechnique->setPolygonOffset(mDefaultPolygonOffset[0], mDefaultPolygonOffset[1]);

        if (settings.mUseFrontFaceCulling)
            mShadowTechnique->enableFrontFaceCulling();
        else
            mShadowTechnique->disableFrontFaceCulling();

        mShadowSettings->setMultipleShadowMapHint(osgShadow::ShadowSettings::CASCADED);

        if (settings.mEnableDebugHud)
            mShadowTechnique->enableDebugHUD();
        else
            mShadowTechnique->disableDebugHUD();
    }

    void ShadowManager::updateMapSettings(const Settings::ShadowsCategory& settings)
    {
        if (!mShadowMapsAvailable)
            return;

        const float configuredDistance = settings.mMaximumShadowMapDistance;
        const float distance = configuredDistance > 0.f ? configuredDistance : std::numeric_limits<float>::max();
        const float fadeStart = configuredDistance > 0.f ? settings.mShadowFadeStart.get() : 0.5f;
        mShadowSettings->setMaximumShadowMapDistance(distance);
        mShadowTechnique->setShadowFadeStart(distance * fadeStart);

        const int maxSize = std::min<int>(getGLExtensions().maxTextureSize, std::numeric_limits<short>::max());
        const auto mapSize = static_cast<short>(std::clamp(settings.mShadowMapResolution.get(), 1, maxSize));
        mShadowSettings->setTextureSize(osg::Vec2s(mapSize, mapSize));
        mShadowTechnique->setSplitPointUniformLogarithmicRatio(settings.mSplitPointUniformLogarithmicRatio);
        mShadowTechnique->setSplitPointDeltaBias(settings.mSplitPointBias);
        mShadowTechnique->invalidateShadowMaps();
    }

    void ShadowManager::setPlayerCell(std::string_view name)
    {
        mShadowTechnique->setRegionalShadowBounds(
            !mRegionalShadowCell.empty() && Misc::StringUtils::ciEqual(name, mRegionalShadowCell)
                ? mRegionalShadowBounds : std::array<osg::BoundingBoxd, 2>{});
        const auto& offset = !mRegionalPolygonOffsetCell.empty()
                && Misc::StringUtils::ciEqual(name, mRegionalPolygonOffsetCell)
            ? mRegionalPolygonOffset
            : mDefaultPolygonOffset;
        mShadowTechnique->setPolygonOffset(offset[0], offset[1]);
    }

    void ShadowManager::disableShadowsForStateSet(osg::StateSet& stateset) const
    {
        if (!mShadowMapsAvailable)
            return;

        osg::ref_ptr<osg::Image> fakeShadowMapImage = new osg::Image();
        fakeShadowMapImage->allocateImage(1, 1, 1, GL_DEPTH_COMPONENT, GL_FLOAT);
        *(float*)fakeShadowMapImage->data() = std::numeric_limits<float>::infinity();
        osg::ref_ptr<osg::Texture> fakeShadowMapTexture = new osg::Texture2D(fakeShadowMapImage);
        fakeShadowMapTexture->setWrap(osg::Texture::WRAP_S, osg::Texture::CLAMP_TO_EDGE);
        fakeShadowMapTexture->setWrap(osg::Texture::WRAP_T, osg::Texture::CLAMP_TO_EDGE);
        fakeShadowMapTexture->setShadowComparison(true);
        fakeShadowMapTexture->setShadowCompareFunc(osg::Texture::ShadowCompareFunc::ALWAYS);
        for (unsigned int i = mShadowSettings->getBaseShadowTextureUnit();
             i < mShadowSettings->getBaseShadowTextureUnit() + mShadowSettings->getNumShadowMapsPerLight(); ++i)
        {
            stateset.setTextureAttribute(i, fakeShadowMapTexture,
                osg::StateAttribute::ON | osg::StateAttribute::OVERRIDE | osg::StateAttribute::PROTECTED);
            stateset.addUniform(new osg::Uniform(
                ("shadowTexture" + std::to_string(i - mShadowSettings->getBaseShadowTextureUnit())).c_str(),
                static_cast<int>(i)));
        }
        stateset.addUniform(new osg::Uniform("maximumShadowMapDistance", 0.00001f));
        stateset.addUniform(new osg::Uniform("shadowFadeStart", 0.0f));
        stateset.addUniform(new osg::Uniform("omw_DirectionalShadowsActive", false),
            osg::StateAttribute::ON | osg::StateAttribute::OVERRIDE | osg::StateAttribute::PROTECTED);
    }

    ShadowManager::ShadowManager(osg::ref_ptr<osg::Group> sceneRoot, osg::ref_ptr<osg::Group> rootNode,
        unsigned int worldMask, const Settings::ShadowsCategory& settings,
        Shader::ShaderManager& shaderManager, int otherTextureUnits)
        : mShadowedScene(new osgShadow::ShadowedScene)
        , mShadowTechnique(new MWShadowTechnique)
    {
        if (sInstance)
            throw std::logic_error("A ShadowManager already exists");

        mShadowedScene->setShadowTechnique(mShadowTechnique);

        if (Stereo::getStereo())
            Stereo::Manager::instance().setShadowTechnique(mShadowTechnique);

        mShadowedScene->addChild(sceneRoot);
        rootNode->addChild(mShadowedScene);
        mShadowedScene->setNodeMask(sceneRoot->getNodeMask());

        mShadowSettings = mShadowedScene->getShadowSettings();
        const int count = settings.mNumberOfShadowMaps;
        // Keep texture bindings stable for the main scene, reflections and previews across live toggles.
        mShadowMapsAvailable = shaderManager.getAvailableTextureUnits() > count + otherTextureUnits;
        if (mShadowMapsAvailable)
        {
            setupShadowSettings(settings, shaderManager.reserveGlobalTextureUnits(
                Shader::ShaderManager::Slot::ShadowMaps, count));
            osg::ref_ptr<osg::StateSet> unshadowed = new osg::StateSet;
            disableShadowsForStateSet(*unshadowed);
            mShadowTechnique->setUnshadowedState(unshadowed);
        }

        mShadowTechnique->setupCastingShader(shaderManager);
        mShadowTechnique->setWorldMask(worldMask);

        setSceneMode(true, false);

        sInstance = this;
    }

    ShadowManager::~ShadowManager()
    {
        if (Stereo::getStereo())
            Stereo::Manager::instance().setShadowTechnique(nullptr);
    }

    Shader::ShaderManager::DefineMap ShadowManager::getShadowDefines(const Settings::ShadowsCategory& settings) const
    {
        if (!mShadowMapsAvailable)
            return getShadowsDisabledDefines();

        Shader::ShaderManager::DefineMap definesWithShadows;

        definesWithShadows["shadows_enabled"] = "1";

        for (unsigned int i = 0; i < mShadowSettings->getNumShadowMapsPerLight(); ++i)
            definesWithShadows["shadow_texture_unit_list"] += std::to_string(i) + ",";
        // remove extra comma
        definesWithShadows["shadow_texture_unit_list"] = definesWithShadows["shadow_texture_unit_list"].substr(
            0, definesWithShadows["shadow_texture_unit_list"].length() - 1);

        definesWithShadows["useShadowDebugOverlay"] = settings.mEnableDebugOverlay ? "1" : "0";

        // switch this to reading settings if it's ever exposed to the user
        definesWithShadows["perspectiveShadowMaps"]
            = mShadowSettings->getShadowMapProjectionHint() == ShadowSettings::PERSPECTIVE_SHADOW_MAP ? "1" : "0";

        definesWithShadows["disableNormalOffsetShadows"] = settings.mNormalOffsetDistance == 0.0 ? "1" : "0";

        definesWithShadows["shadowNormalOffset"] = std::to_string(settings.mNormalOffsetDistance);
        definesWithShadows["limitShadowMapDistance"] = "1";

        return definesWithShadows;
    }

    Shader::ShaderManager::DefineMap ShadowManager::getShadowsDisabledDefines()
    {
        Shader::ShaderManager::DefineMap definesWithoutShadows;

        definesWithoutShadows["shadows_enabled"] = "0";

        definesWithoutShadows["shadow_texture_unit_list"] = "";

        definesWithoutShadows["useShadowDebugOverlay"] = "0";

        definesWithoutShadows["perspectiveShadowMaps"] = "0";

        definesWithoutShadows["disableNormalOffsetShadows"] = "0";

        definesWithoutShadows["shadowNormalOffset"] = "0.0";
        definesWithoutShadows["limitShadowMapDistance"] = "0";

        return definesWithoutShadows;
    }

    void ShadowManager::setCasterMasks(unsigned int outdoor, unsigned int indoor, bool playerShadows)
    {
        mOutdoorShadowCastingMask = outdoor;
        mIndoorShadowCastingMask = indoor;
        mShadowTechnique->setPlayerShadowFocus(mShadowMapsAvailable && playerShadows
            && mShadowSettings->getNumShadowMapsPerLight() >= 4 && !Stereo::getStereo());
    }

    void ShadowManager::setSceneMode(bool outdoors, bool enabled)
    {
        mShadowSettings->setCastsShadowTraversalMask(outdoors ? mOutdoorShadowCastingMask : mIndoorShadowCastingMask);
        if (mShadowMapsAvailable && enabled)
            mShadowTechnique->enableShadows();
        else
            mShadowTechnique->disableShadows();
    }
}
