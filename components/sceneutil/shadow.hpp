#ifndef COMPONENTS_SCENEUTIL_SHADOW_H
#define COMPONENTS_SCENEUTIL_SHADOW_H

#include <array>
#include <string>
#include <string_view>

#include <osg/BoundingBox>

#include <components/shader/shadermanager.hpp>

namespace osg
{
    class StateSet;
    class Group;
}

namespace osgShadow
{
    class ShadowSettings;
    class ShadowedScene;
}

namespace Settings
{
    struct ShadowsCategory;
}

namespace SceneUtil
{
    class MWShadowTechnique;
    class ShadowManager
    {
    public:
        static Shader::ShaderManager::DefineMap getShadowsDisabledDefines();
        static bool isValidRegionalShadowFocus(std::string_view value);
        static bool isValidRegionalShadowPolygonOffset(std::string_view value);

        static const ShadowManager& instance();

        explicit ShadowManager(osg::ref_ptr<osg::Group> sceneRoot, osg::ref_ptr<osg::Group> rootNode,
            unsigned int worldMask, const Settings::ShadowsCategory& settings,
            Shader::ShaderManager& shaderManager, int otherTextureUnits);
        ~ShadowManager();

        void disableShadowsForStateSet(osg::StateSet& stateset) const;
        MWShadowTechnique& getShadowTechnique() { return *mShadowTechnique; }

        Shader::ShaderManager::DefineMap getShadowDefines(const Settings::ShadowsCategory& settings) const;
        void updateMapSettings(const Settings::ShadowsCategory& settings);

        void setCasterMasks(unsigned int outdoor, unsigned int indoor, bool playerShadows);
        void setSceneMode(bool outdoors, bool enabled);

        void setPlayerCell(std::string_view name);

    protected:
        static ShadowManager* sInstance;

        void setupShadowSettings(const Settings::ShadowsCategory& settings, int baseTextureUnit);

        bool mShadowMapsAvailable = false;

        osg::ref_ptr<osgShadow::ShadowedScene> mShadowedScene;
        osg::ref_ptr<osgShadow::ShadowSettings> mShadowSettings;
        osg::ref_ptr<MWShadowTechnique> mShadowTechnique;

        std::string mRegionalShadowCell;
        std::array<osg::BoundingBoxd, 2> mRegionalShadowBounds;
        std::string mRegionalPolygonOffsetCell;
        std::array<float, 2> mRegionalPolygonOffset{};
        std::array<float, 2> mDefaultPolygonOffset{};

        unsigned int mOutdoorShadowCastingMask = 0;
        unsigned int mIndoorShadowCastingMask = 0;
    };
}

#endif // COMPONENTS_SCENEUTIL_SHADOW_H
