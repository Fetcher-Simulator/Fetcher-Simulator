#include "util.hpp"

#include <algorithm>
#include <array>
#include <iterator>
#include <vector>

#include <osg/FrameBufferObject>
#include <osg/GLExtensions>
#include <osg/Multisample>
#include <osg/Node>
#include <osg/ValueObject>

#include <components/misc/resourcehelpers.hpp>
#include <components/resource/imagemanager.hpp>
#include <components/resource/resourcesystem.hpp>
#include <components/resource/scenemanager.hpp>
#include <components/sceneutil/depth.hpp>
#include <components/sceneutil/texturetype.hpp>
#include <components/sceneutil/visitor.hpp>
#include <components/settings/values.hpp>
#include <components/stereo/stereomanager.hpp>

#include "../mwbase/environment.hpp"

namespace MWRender
{
    namespace
    {
        constexpr std::array sStandardAntialiasingLevels{ 0, 2, 4, 8, 16 };
        std::vector<int> sAntialiasingLevels{ 0 };

        struct TextureOverrideVisitor : osg::NodeVisitor
        {
            explicit TextureOverrideVisitor(VFS::Path::NormalizedView texture, Resource::ResourceSystem* resourcesystem)
                : osg::NodeVisitor(TRAVERSE_ALL_CHILDREN)
                , mTexture(texture)
                , mResourcesystem(resourcesystem)
            {
            }

            void apply(osg::Node& node) override
            {
                int index = 0;
                if (node.getUserValue("overrideFx", index))
                {
                    if (index == 1)
                        overrideTexture(mTexture, mResourcesystem, node);
                }
                traverse(node);
            }

            VFS::Path::NormalizedView mTexture;
            Resource::ResourceSystem* mResourcesystem;
        };
    }

    void overrideFirstRootTexture(
        VFS::Path::NormalizedView texture, Resource::ResourceSystem* resourceSystem, osg::Node& node)
    {
        TextureOverrideVisitor overrideVisitor(texture, resourceSystem);
        node.accept(overrideVisitor);
    }

    void overrideTexture(VFS::Path::NormalizedView texture, Resource::ResourceSystem* resourceSystem, osg::Node& node)
    {
        if (texture.empty())
            return;
        const VFS::Path::Normalized correctedTexture
            = Misc::ResourceHelpers::correctTexturePath(texture, *resourceSystem->getVFS());
        // Not sure if wrap settings should be pulled from the overridden texture?
        osg::ref_ptr<osg::Texture2D> tex
            = new osg::Texture2D(resourceSystem->getImageManager()->getImage(correctedTexture));
        tex->setWrap(osg::Texture::WRAP_S, osg::Texture::CLAMP_TO_EDGE);
        tex->setWrap(osg::Texture::WRAP_T, osg::Texture::CLAMP_TO_EDGE);
        resourceSystem->getSceneManager()->applyFilterSettings(tex);

        osg::ref_ptr<osg::StateSet> stateset;
        if (const osg::StateSet* const src = node.getStateSet())
            stateset = new osg::StateSet(*src, osg::CopyOp::SHALLOW_COPY);
        else
            stateset = new osg::StateSet;

        stateset->setTextureAttribute(0, tex, osg::StateAttribute::OVERRIDE);
        stateset->setTextureAttribute(0, new SceneUtil::TextureType("diffuseMap"), osg::StateAttribute::OVERRIDE);

        node.setStateSet(stateset);
    }

    bool shouldAddMSAAIntermediateTarget()
    {
        return Settings::shaders().mAntialiasAlphaTest && MWBase::Environment::get().getMultisampleCount() > 1;
    }

    bool canChangeAntialiasingLive()
    {
        // These paths create additional targets or material states using the startup sample count.
        return !Stereo::getStereo() && !Settings::shaders().mAntialiasAlphaTest;
    }

    void detectAntialiasingLevels(const osg::GLExtensions& extensions)
    {
        sAntialiasingLevels = { 0 };
        if (!extensions.isRenderbufferMultisampleSupported() || !extensions.glBlitFramebuffer)
            return;

        GLint maxSamples = 0;
        glGetIntegerv(GL_MAX_SAMPLES_EXT, &maxSamples);
        for (const int samples : sStandardAntialiasingLevels)
            if (samples > 0 && samples <= maxSamples)
                sAntialiasingLevels.push_back(samples);

        const int configuredSamples = Settings::video().mAntialiasing;
        const auto configured = std::lower_bound(
            sAntialiasingLevels.begin(), sAntialiasingLevels.end(), configuredSamples);
        if (configuredSamples > 1 && configuredSamples <= maxSamples
            && (configured == sAntialiasingLevels.end() || *configured != configuredSamples))
            sAntialiasingLevels.insert(configured, configuredSamples);

        using FormatQuery = void(GL_APIENTRY*)(GLenum, GLenum, GLenum, GLsizei, GLint*);
        FormatQuery query = nullptr;
        if ((extensions.glVersion < 4.2f
                && !osg::isGLExtensionSupported(extensions.contextID, "GL_ARB_internalformat_query"))
            || !osg::setGLExtensionFuncPtr(query, "glGetInternalformativ"))
            return;

        constexpr GLenum numSampleCounts = 0x9380; // GL_NUM_SAMPLE_COUNTS
        for (const GLenum format : { GLenum(GL_RGBA8), GLenum(GL_RGB8), GLenum(GL_DEPTH24_STENCIL8),
                 SceneUtil::AutoDepth::depthInternalFormat() })
        {
            GLint count = 0;
            query(GL_RENDERBUFFER_EXT, format, numSampleCounts, 1, &count);
            std::vector<GLint> samples(count);
            if (count > 0)
                query(GL_RENDERBUFFER_EXT, format, GL_SAMPLES_ARB, count, samples.data());
            std::erase_if(sAntialiasingLevels,
                [&](int level) { return level != 0 && std::find(samples.begin(), samples.end(), level) == samples.end(); });
        }
    }

    std::span<const int> getAntialiasingLevels()
    {
        if (canChangeAntialiasingLive())
            return sAntialiasingLevels;
        return sStandardAntialiasingLevels;
    }

    int supportedAntialiasing(int requested)
    {
        const auto levels = getAntialiasingLevels();
        return *std::prev(std::upper_bound(levels.begin(), levels.end(), std::max(0, requested)));
    }
}
