#ifndef OPENMW_COMPONENTS_SETTINGS_CATEGORIES_SHADOWS_H
#define OPENMW_COMPONENTS_SETTINGS_CATEGORIES_SHADOWS_H

#include <components/settings/sanitizerimpl.hpp>
#include <components/settings/settingvalue.hpp>

#include <osg/Math>
#include <osg/Vec2f>
#include <osg/Vec3f>

#include <cstdint>
#include <string>
#include <string_view>

namespace Settings
{
    struct ShadowsCategory : WithIndex
    {
        using WithIndex::WithIndex;

        SettingValue<bool> mEnableShadows{ mIndex, "Shadows", "enable shadows" };
        SettingValue<bool> mEnablePointLightShadows{ mIndex, "Shadows", "enable point light shadows" };
        SettingValue<bool> mShadowsInInteriors{ mIndex, "Shadows", "shadows in interiors" };
        SettingValue<bool> mShadowsInExteriors{ mIndex, "Shadows", "shadows in exteriors" };
        SettingValue<bool> mShadowsInQuasiExteriors{ mIndex, "Shadows", "shadows in quasi exteriors" };
        SettingValue<bool> mHeldLightShadowsOnlyIndoors{ mIndex, "Shadows", "held light shadows only indoors" };
        SettingValue<int> mPointLightShadowResolution{ mIndex, "Shadows", "point light shadow resolution",
            makeClampSanitizerInt(128, 2048) };
        SettingValue<float> mPointLightShadowDistance{ mIndex, "Shadows", "point light shadow distance",
            makeClampSanitizerFloat(0.f, 65536.f) };
        SettingValue<float> mPointLightShadowBias{ mIndex, "Shadows", "point light shadow bias",
            makeClampSanitizerFloat(0.f, 16.f) };
        SettingValue<float> mPointLightShadowNormalBias{ mIndex, "Shadows", "point light shadow normal bias",
            makeClampSanitizerFloat(0.f, 16.f) };
        SettingValue<int> mNumberOfShadowMaps{ mIndex, "Shadows", "number of shadow maps",
            makeClampSanitizerInt(1, 8) };
        SettingValue<float> mMaximumShadowMapDistance{ mIndex, "Shadows", "maximum shadow map distance" };
        SettingValue<float> mShadowFadeStart{ mIndex, "Shadows", "shadow fade start", makeClampSanitizerFloat(0, 1) };
        SettingValue<float> mSplitPointUniformLogarithmicRatio{ mIndex, "Shadows",
            "split point uniform logarithmic ratio", makeClampSanitizerFloat(0, 1) };
        SettingValue<float> mSplitPointBias{ mIndex, "Shadows", "split point bias" };
        SettingValue<std::string> mRegionalShadowFocus{ mIndex, "Shadows", "regional shadow focus" };
        SettingValue<std::string> mRegionalShadowPolygonOffset{ mIndex, "Shadows", "regional shadow polygon offset" };
        SettingValue<bool> mEnableDebugHud{ mIndex, "Shadows", "enable debug hud" };
        SettingValue<bool> mEnableDebugOverlay{ mIndex, "Shadows", "enable debug overlay" };
        SettingValue<std::string> mComputeSceneBounds{ mIndex, "Shadows", "compute scene bounds",
            makeEnumSanitizerString({ "primitives", "bounds", "none" }) };
        SettingValue<int> mShadowMapResolution{ mIndex, "Shadows", "shadow map resolution" };
        SettingValue<float> mMinimumLispsmNearFarRatio{ mIndex, "Shadows", "minimum lispsm near far ratio",
            makeMaxStrictSanitizerFloat(0) };
        SettingValue<float> mPolygonOffsetFactor{ mIndex, "Shadows", "polygon offset factor" };
        SettingValue<float> mPolygonOffsetUnits{ mIndex, "Shadows", "polygon offset units" };
        SettingValue<float> mNormalOffsetDistance{ mIndex, "Shadows", "normal offset distance" };
        SettingValue<bool> mUseFrontFaceCulling{ mIndex, "Shadows", "use front face culling" };
        SettingValue<bool> mActorShadows{ mIndex, "Shadows", "actor shadows" };
        SettingValue<bool> mPlayerShadows{ mIndex, "Shadows", "player shadows" };
        SettingValue<bool> mTerrainShadows{ mIndex, "Shadows", "terrain shadows" };
        SettingValue<bool> mObjectShadows{ mIndex, "Shadows", "object shadows" };
        SettingValue<bool> mEnableIndoorShadows{ mIndex, "Shadows", "enable indoor shadows" };
    };
}

#endif
