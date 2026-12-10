#ifndef OPENMW_COMPONENTS_SCENEUTIL_CLUSTEREDLIGHTING_HPP
#define OPENMW_COMPONENTS_SCENEUTIL_CLUSTEREDLIGHTING_HPP

#include <cstdint>
#include <osg/Vec4f>

namespace SceneUtil
{
    struct Cluster
    {
        osg::Vec4f mMinPoint;
        osg::Vec4f mMaxPoint;
    };

    struct LightGrid
    {
        std::uint32_t mOffset;
        std::uint32_t mCount;
    };

    struct PointLight
    {
        osg::Vec4f mPosition;
        osg::Vec4f mDiffuse;
        osg::Vec4f mAmbient;
        osg::Vec4f mSpecular;
        float mConstant;
        float mLinear;
        float mQuadratic;
        float mRadius;
        // Static/dynamic shadow layer indices and their respective strengths.
        osg::Vec4f mShadows{};
        osg::Vec4f mTubeAxis{}; // View-space unit axis and half length.
        osg::Vec4f mTubeFacing{}; // View-space direction away from the backing.
    };

    static_assert(sizeof(PointLight) == 128); // std430 stride of the matching GLSL struct.
}

#endif
