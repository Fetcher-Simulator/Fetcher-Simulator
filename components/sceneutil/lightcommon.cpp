
#include "lightcommon.hpp"
#include <components/esm3/loadligh.hpp>
#include <components/esm4/loadligh.hpp>
#include <components/sceneutil/util.hpp>

#include <charconv>
#include <cmath>
#include <numbers>

namespace SceneUtil
{
    LightCommon::LightCommon(const ESM::Light& light)
        : mFlicker(light.mData.mFlags & ESM::Light::Flicker)
        , mFlickerSlow(light.mData.mFlags & ESM::Light::FlickerSlow)
        , mNegative(light.mData.mFlags & ESM::Light::Negative)
        , mPulse(light.mData.mFlags & ESM::Light::Pulse)
        , mPulseSlow(light.mData.mFlags & ESM::Light::PulseSlow)
        , mOffDefault(light.mData.mFlags & ESM::Light::OffDefault)
        , mColor(SceneUtil::colourFromRGB(light.mData.mColor))
        , mRadius(static_cast<float>(light.mData.mRadius))

    {
        // Meshless LIGH records can opt into an upright fixture emitter without a new ESM subrecord.
        std::string_view shape = light.mName;
        constexpr std::string_view prefix = "fetcher:tube-z:";
        if (!light.mModel.empty() || (light.mData.mFlags & ESM::Light::Carry) || mNegative)
            return;
        if (shape == "fetcher:wide-bulb")
        {
            mWideBulb = true;
            return;
        }
        if (!shape.starts_with(prefix))
            return;
        shape.remove_prefix(prefix.size());

        int yaw = 0;
        int halfLength = 0;
        const char* end = shape.data() + shape.size();
        const auto angle = std::from_chars(shape.data(), end, yaw);
        if (angle.ec != std::errc{} || angle.ptr == end || *angle.ptr != ':' || yaw < 0 || yaw >= 360)
            return;
        const auto length = std::from_chars(angle.ptr + 1, end, halfLength);
        if (length.ec != std::errc{} || length.ptr != end || halfLength <= 0 || halfLength > mRadius)
            return;

        const float radians = static_cast<float>(yaw) * (std::numbers::pi_v<float> / 180.f);
        mTubeHalfLength = static_cast<float>(halfLength);
        mTubeFacing.set(std::cos(radians), std::sin(radians));
    }
    LightCommon::LightCommon(const ESM4::Light& light)
        : mFlicker(light.mData.flags & ESM4::Light::Flicker)
        , mFlickerSlow(light.mData.flags & ESM4::Light::FlickerSlow)
        , mNegative(light.mData.flags & ESM::Light::Negative)
        , mPulse(light.mData.flags & ESM4::Light::Pulse)
        , mPulseSlow(light.mData.flags & ESM4::Light::PulseSlow)
        , mOffDefault(light.mData.flags & ESM4::Light::OffDefault)
        , mColor(SceneUtil::colourFromRGB(light.mData.colour))
        , mRadius(static_cast<float>(light.mData.radius))

    {
    }
}
