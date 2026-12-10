#include "animationbindings.hpp"

#include <tuple>

#include <components/lua/luastate.hpp>
#include <components/lua/utilpackage.hpp>
#include <components/misc/finitevalues.hpp>


#include "../mwbase/environment.hpp"
#include "../mwbase/mechanicsmanager.hpp"
#include "../mwbase/world.hpp"

#include "../mwmechanics/character.hpp"

#include "context.hpp"
#include "luamanagerimp.hpp"

namespace MWLua
{
    namespace
    {
        using BlendMask = MWRender::Animation::BlendMask;
        using BoneGroup = MWRender::Animation::BoneGroup;
        using Priority = MWMechanics::Priority;
        using AnimationPriorities = MWRender::Animation::AnimPriority;

        const MWWorld::Ptr& getMutablePtrOrThrow(const Object& object)
        {
            const MWWorld::Ptr& ptr = object.ptr();
            if (!ptr.getRefData().isEnabled())
                throw std::runtime_error("Can't use a disabled object");

            return ptr;
        }

        MWRender::Animation* getMutableAnimationOrThrow(const Object& object)
        {
            const MWWorld::Ptr& ptr = getMutablePtrOrThrow(object);
            auto world = MWBase::Environment::get().getWorld();
            MWRender::Animation* anim = world->getAnimation(ptr);
            if (!anim)
                throw std::runtime_error("Object has no animation");
            return anim;
        }

        const MWRender::Animation* getConstAnimationOrThrow(const Object& object)
        {
            auto world = MWBase::Environment::get().getWorld();
            const MWRender::Animation* anim = world->getAnimation(object.ptr());
            if (!anim)
                throw std::runtime_error("Object has no animation");
            return anim;
        }

        AnimationPriorities getPriorityArgument(const sol::table& args)
        {
            auto asPriorityEnum = args.get<sol::optional<Priority>>("priority");
            if (asPriorityEnum)
                return asPriorityEnum.value();

            auto asTable = args.get<sol::optional<sol::table>>("priority");
            if (asTable)
            {
                AnimationPriorities priorities = AnimationPriorities(Priority::Priority_Default);
                for (const auto& entry : asTable.value())
                {
                    if (!entry.first.is<BoneGroup>() || !entry.second.is<Priority>())
                        throw std::runtime_error("Priority table must consist of BoneGroup-Priority pairs only");
                    auto group = entry.first.as<BoneGroup>();
                    auto priority = entry.second.as<Priority>();
                    if (group < 0 || group >= BoneGroup::Num_BoneGroups)
                        throw std::runtime_error("Invalid bonegroup: " + std::to_string(group));
                    priorities[group] = priority;
                }

                return priorities;
            }

            return Priority::Priority_Default;
        }
    }

    sol::table initAnimationPackage(const Context& context)
    {
        using Misc::FiniteFloat;

        auto view = context.sol();
        auto mechanics = MWBase::Environment::get().getMechanicsManager();

        sol::table api(view, sol::create);

        api["PRIORITY"]
            = LuaUtil::makeStrictReadOnly(LuaUtil::tableFromPairs<std::string_view, MWMechanics::Priority>(view,
                {
                    { "Default", MWMechanics::Priority::Priority_Default },
                    { "WeaponLowerBody", MWMechanics::Priority::Priority_WeaponLowerBody },
                    { "SneakIdleLowerBody", MWMechanics::Priority::Priority_SneakIdleLowerBody },
                    { "SwimIdle", MWMechanics::Priority::Priority_SwimIdle },
                    { "Jump", MWMechanics::Priority::Priority_Jump },
                    { "Movement", MWMechanics::Priority::Priority_Movement },
                    { "Hit", MWMechanics::Priority::Priority_Hit },
                    { "Weapon", MWMechanics::Priority::Priority_Weapon },
                    { "Block", MWMechanics::Priority::Priority_Block },
                    { "Knockdown", MWMechanics::Priority::Priority_Knockdown },
                    { "Torch", MWMechanics::Priority::Priority_Torch },
                    { "Storm", MWMechanics::Priority::Priority_Storm },
                    { "Death", MWMechanics::Priority::Priority_Death },
                    { "Scripted", MWMechanics::Priority::Priority_Scripted },
                }));

        api["BLEND_MASK"] = LuaUtil::makeStrictReadOnly(LuaUtil::tableFromPairs<std::string_view, BlendMask>(view,
            {
                { "LowerBody", BlendMask::BlendMask_LowerBody },
                { "Torso", BlendMask::BlendMask_Torso },
                { "LeftArm", BlendMask::BlendMask_LeftArm },
                { "RightArm", BlendMask::BlendMask_RightArm },
                { "UpperBody", BlendMask::BlendMask_UpperBody },
                { "All", BlendMask::BlendMask_All },
            }));

        api["BONE_GROUP"] = LuaUtil::makeStrictReadOnly(LuaUtil::tableFromPairs<std::string_view, BoneGroup>(view,
            {
                { "LowerBody", BoneGroup::BoneGroup_LowerBody },
                { "Torso", BoneGroup::BoneGroup_Torso },
                { "LeftArm", BoneGroup::BoneGroup_LeftArm },
                { "RightArm", BoneGroup::BoneGroup_RightArm },
            }));

        api["hasAnimation"] = [](const LObject& object) -> bool {
            return MWBase::Environment::get().getWorld()->getAnimation(object.ptr()) != nullptr;
        };

        // equivalent to MWScript's SkipAnim
        api["skipAnimationThisFrame"] = [mechanics](const SelfObject& object) {
            const MWWorld::Ptr& ptr = getMutablePtrOrThrow(object);
            // This sets a flag that is only used during the update pass, so
            // there's no need to queue
            mechanics->skipAnimation(ptr);
        };

        api["getTextKeyTime"] = [](const LObject& object, std::string_view key) -> sol::optional<float> {
            float time = getConstAnimationOrThrow(object)->getTextKeyTime(key);
            if (time >= 0.f)
                return time;
            return sol::nullopt;
        };
        api["isPlaying"] = [](const LObject& object, std::string_view groupname) {
            return getConstAnimationOrThrow(object)->isPlaying(groupname);
        };
        api["getCurrentTime"] = [](const LObject& object, std::string_view groupname) -> sol::optional<float> {
            float time = getConstAnimationOrThrow(object)->getCurrentTime(groupname);
            if (time >= 0.f)
                return time;
            return sol::nullopt;
        };
        api["isLoopingAnimation"] = [](const LObject& object, std::string_view groupname) {
            return getConstAnimationOrThrow(object)->isLoopingAnimation(groupname);
        };
        api["cancel"] = [](const SelfObject& object, std::string_view groupname) {
            return getMutableAnimationOrThrow(object)->disable(groupname);
        };
        api["setLoopingEnabled"] = [](const SelfObject& object, std::string_view groupname, bool enabled) {
            return getMutableAnimationOrThrow(object)->setLoopingEnabled(groupname, enabled);
        };
        // MWRender::Animation::getInfo can also return the current speed multiplier, but this is never used.
        api["getCompletion"] = [](const LObject& object, std::string_view groupname) -> sol::optional<float> {
            float completion = 0.f;
            if (getConstAnimationOrThrow(object)->getInfo(groupname, &completion))
                return completion;
            return sol::nullopt;
        };
        api["getLoopCount"] = [](const LObject& object, std::string groupname) -> sol::optional<uint32_t> {
            uint32_t loops = 0;
            if (getConstAnimationOrThrow(object)->getInfo(groupname, nullptr, nullptr, &loops))
                return loops;
            return sol::nullopt;
        };
        api["getSpeed"] = [](const LObject& object, std::string groupname) -> sol::optional<float> {
            float speed = 0.f;
            if (getConstAnimationOrThrow(object)->getInfo(groupname, nullptr, &speed, nullptr))
                return speed;
            return sol::nullopt;
        };
        api["setSpeed"] = [](const SelfObject& object, std::string groupname, const FiniteFloat speed) {
            getMutableAnimationOrThrow(object)->adjustSpeedMult(groupname, speed);
        };
        api["getActiveGroup"] = [](const LObject& object, MWRender::BoneGroup boneGroup) -> std::string_view {
            if (boneGroup < 0 || boneGroup >= BoneGroup::Num_BoneGroups)
                throw std::runtime_error("Invalid bonegroup: " + std::to_string(boneGroup));
            return getConstAnimationOrThrow(object)->getActiveGroup(boneGroup);
        };

        // Clears out the animation queue, and cancel any animation currently playing from the queue
        api["clearAnimationQueue"] = [mechanics](const SelfObject& object, bool clearScripted) {
            const MWWorld::Ptr& ptr = getMutablePtrOrThrow(object);
            mechanics->clearAnimationQueue(ptr, clearScripted);
        };

        // Extended variant of MWScript's PlayGroup and LoopGroup
        api["playQueued"] = sol::overload(
            [mechanics](const SelfObject& object, const std::string& groupname, const sol::table& options) {
                uint32_t numberOfLoops = options.get_or("loops", std::numeric_limits<uint32_t>::max());
                float speed = options.get_or("speed", 1.f);
                std::string startKey = options.get_or<std::string>("startKey", "start");
                std::string stopKey = options.get_or<std::string>("stopKey", "stop");
                bool forceLoop = options.get_or("forceLoop", false);

                const MWWorld::Ptr& ptr = getMutablePtrOrThrow(object);
                mechanics->playAnimationGroupLua(ptr, groupname, numberOfLoops, speed, startKey, stopKey, forceLoop);
            },
            [mechanics](const SelfObject& object, const std::string& groupname) {
                const MWWorld::Ptr& ptr = getMutablePtrOrThrow(object);
                mechanics->playAnimationGroupLua(
                    ptr, groupname, std::numeric_limits<int>::max(), 1, "start", "stop", false);
            });

        api["playBlended"] = [](const SelfObject& object, std::string_view groupName, const sol::table& options) {
            uint32_t loops = options.get_or("loops", 0u);
            MWRender::Animation::AnimPriority priority = getPriorityArgument(options);
            BlendMask blendMask = options.get_or("blendMask", BlendMask::BlendMask_All);
            bool autoDisable = options.get_or("autoDisable", true);
            float speed = options.get_or("speed", 1.0f);
            std::string start = options.get_or<std::string>("startKey", "start");
            std::string stop = options.get_or<std::string>("stopKey", "stop");
            float startPoint = options.get_or("startPoint", 0.0f);
            bool forceLoop = options.get_or("forceLoop", false);

            const std::string lowerGroup = Misc::StringUtils::lowerCase(groupName);

            auto animation = getMutableAnimationOrThrow(object);
            animation->play(lowerGroup, priority, blendMask, autoDisable, speed, start, stop, startPoint, loops,
                forceLoop || animation->isLoopingAnimation(lowerGroup));
        };

        api["hasGroup"] = [](const LObject& object, std::string_view groupname) -> bool {
            const MWRender::Animation* anim = getConstAnimationOrThrow(object);
            return anim->hasAnimation(groupname);
        };

        // Note: This checks the nodemap, and does not read the scene graph itself, and so should be thread safe.
        api["hasBone"] = [](const LObject& object, std::string_view bonename) -> bool {
            const MWRender::Animation* anim = getConstAnimationOrThrow(object);
            return anim->getNode(bonename) != nullptr;
        };

        api["boneTransformsVersion"] = 1;
        api["getBoneNames"] = [context](const LObject& object) {
            if (!context.mLuaManager->isSynchronizedUpdateRunning())
                throw std::runtime_error("Read bone transforms from onFrame or an input callback");
            return sol::as_table(getConstAnimationOrThrow(object)->getBoneNames());
        };
        api["getBoneTransform"] = [context](const LObject& object, std::string_view name,
                                      sol::optional<bool> worldSpace, sol::optional<bool> unposed)
            -> std::tuple<sol::optional<LuaUtil::TransformM>, sol::optional<LuaUtil::TransformQ>> {
            if (!context.mLuaManager->isSynchronizedUpdateRunning())
                throw std::runtime_error("Read bone transforms from onFrame or an input callback");
            const auto matrix = getConstAnimationOrThrow(object)->getBoneTransform(
                name, worldSpace.value_or(false), unposed.value_or(false));
            if (!matrix)
                return { sol::nullopt, sol::nullopt };
            osg::Vec3f position, scale;
            osg::Quat rotation, scaleOrientation;
            matrix->decompose(position, rotation, scale, scaleOrientation);
            return { LuaUtil::asTransform(*matrix), LuaUtil::asTransform(rotation) };
        };
        api["setBoneTransform"] = [context](const LObject& object, std::string name, const sol::table& options) {
            const osg::Vec3f position = options.get<sol::optional<osg::Vec3f>>("position").value_or(osg::Vec3f());
            osg::Quat rotation;
            const sol::object value = options["rotation"];
            if (value != sol::nil)
            {
                if (!value.is<LuaUtil::TransformQ>())
                    throw std::runtime_error("Bone rotation must be a util.transform rotation");
                rotation = value.as<LuaUtil::TransformQ>().mQ;
            }
            const float weight = options.get_or("weight", 1.f);
            const float timeout = options.get_or("timeout", 0.5f);
            if (name.empty() || name.size() > 128
                || !MWRender::ScriptBoneController::valid(position, rotation, weight, timeout))
                throw std::runtime_error("Invalid bone name, position, rotation, weight or timeout");
            // Lua may run alongside rendering. Touch the graph only at the
            // manager's synchronized action boundary and resolve the object again.
            context.mLuaManager->addAction(
                [object = Object(object), name = std::move(name), position, rotation, weight, timeout] {
                    if (object.ptrOrEmpty().isEmpty() || !object.ptr().getRefData().isEnabled())
                        return;
                    if (auto* animation = MWBase::Environment::get().getWorld()->getAnimation(object.ptr()))
                        animation->setScriptBoneTransform(name, position, rotation, weight, timeout);
                },
                "setBoneTransform");
            return true;
        };
        api["clearBoneTransform"] = [context](const LObject& object, std::string name) {
            if (name.empty() || name.size() > 128)
                throw std::runtime_error("Invalid bone name");
            context.mLuaManager->addAction(
                [object = Object(object), name = std::move(name)] {
                    if (object.ptrOrEmpty().isEmpty())
                        return;
                    if (auto* animation = MWBase::Environment::get().getWorld()->getAnimation(object.ptr()))
                        animation->clearScriptBoneTransform(name);
                },
                "clearBoneTransform");
        };

        api["visualAttachmentsVersion"] = 1;
        api["maxVisualAttachments"] = MWRender::Animation::MaxScriptAttachments;
        api["setVisualAttachment"] = [context](const LObject& object, std::string key, std::string model, const sol::table& options) {
            std::string bone=options.get_or<std::string>("bone","Bip01 Spine2");
            const float timeout=options.get_or("timeout",0.5f);
            const bool castsShadows=options.get_or("castsShadows",false);
            osg::Matrixf transform;
            sol::object value=options.get<sol::object>("transform");
            if (value.is<LuaUtil::TransformM>()) transform=LuaUtil::cast<LuaUtil::TransformM>(value).mM;
            else if (value.is<LuaUtil::TransformQ>()) transform=osg::Matrixf(LuaUtil::cast<LuaUtil::TransformQ>(value).mQ);
            else if (value!=sol::nil) throw std::runtime_error("Invalid visual attachment transform");
            bool valid=transform.valid();
            for (unsigned i=0;i<16;++i) valid=valid && std::abs(transform.ptr()[i])<=1000;
            if (key.empty() || key.size()>64 || key.find_first_not_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")!=std::string::npos
                || model.empty() || model.size()>256 || bone.empty() || bone.size()>128 || !valid
                || !std::isfinite(timeout) || timeout<0.05f || timeout>2.f)
                throw std::runtime_error("Invalid visual attachment key, model, bone, transform or timeout");
            context.mLuaManager->addAction([object=Object(object),key=std::move(key),model=std::move(model),bone=std::move(bone),transform,timeout,castsShadows] {
                if (object.ptrOrEmpty().isEmpty() || !object.ptr().getRefData().isEnabled()) return;
                if (auto* animation=MWBase::Environment::get().getWorld()->getAnimation(object.ptr()))
                    animation->setScriptAttachment(key,model,bone,transform,timeout,castsShadows);
            },"setVisualAttachment");
            return true;
        };
        api["clearVisualAttachment"] = [context](const LObject& object,std::string key) {
            if (key.empty() || key.size()>64) throw std::runtime_error("Invalid visual attachment key");
            context.mLuaManager->addAction([object=Object(object),key=std::move(key)] {
                if (object.ptrOrEmpty().isEmpty()) return;
                if (auto* animation=MWBase::Environment::get().getWorld()->getAnimation(object.ptr())) animation->clearScriptAttachment(key);
            },"clearVisualAttachment");
        };
        api["visualAttachmentCount"] = [context](const LObject& object) {
            if (!context.mLuaManager->isSynchronizedUpdateRunning()) throw std::runtime_error("Read visual attachments from onFrame or input");
            return getConstAnimationOrThrow(object)->scriptAttachmentCount();
        };

        api["addVfx"] = [context](const Object& object, std::string_view model, sol::optional<sol::table> options) {
            if (!object.isGObject() && !object.isSelfObject())
                throw std::runtime_error("Can only be used in global scripts or in local scripts on self.");

            if (options)
            {
                sol::object transformObject = options->get<sol::object>("transform");
                std::optional<osg::Matrixf> transform;
                if (transformObject.is<LuaUtil::TransformM>())
                    transform = LuaUtil::cast<LuaUtil::TransformM>(transformObject).mM;
                else if (transformObject.is<LuaUtil::TransformQ>())
                    transform = osg::Matrixf(LuaUtil::cast<LuaUtil::TransformQ>(transformObject).mQ);
                if (transform.has_value() && !transform->valid())
                    throw std::runtime_error("Transform provided for 'addVfx' is invalid");

                sol::object worldTransformObject = options->get<sol::object>("worldTransform");
                std::optional<osg::Matrixf> worldTransform;
                if (worldTransformObject != sol::nil)
                {
                    if (!worldTransformObject.is<LuaUtil::TransformM>())
                        throw std::runtime_error("worldTransform provided for 'addVfx' must include position");
                    worldTransform = LuaUtil::cast<LuaUtil::TransformM>(worldTransformObject).mM;
                    if (!worldTransform->valid())
                        throw std::runtime_error("worldTransform provided for 'addVfx' is invalid");
                }
                const bool nearestBone = options->get_or("attachToNearestBone", false);
                const float nearestBoneOffsetScale = options->get_or("nearestBoneOffsetScale", 1.f);
                if (nearestBone && !worldTransform)
                    throw std::runtime_error("attachToNearestBone requires worldTransform");
                if (nearestBoneOffsetScale < 0.f || nearestBoneOffsetScale > 1.f)
                    throw std::runtime_error("nearestBoneOffsetScale must be between 0 and 1");

                context.mLuaManager->addAction(
                    [object = Object(object), model = std::string(model),
                        effectId = options->get_or<std::string>("vfxId", ""), loop = options->get_or("loop", false),
                        boneName = options->get_or<std::string>("boneName", ""),
                        particleTexture = options->get_or<std::string>("particleTextureOverride", ""),
                        useAmbientLight = options->get_or("useAmbientLight", true),
                        autoTransform = options->get_or("autoTransform", true), transform, worldTransform, nearestBone,
                        nearestBoneOffsetScale] {
                        MWRender::Animation* anim = getMutableAnimationOrThrow(object);
                        std::string resolvedBoneName = boneName;
                        std::optional<osg::Matrixf> resolvedTransform = transform;
                        bool resolvedAutoTransform = autoTransform;
                        if (nearestBone)
                        {
                            auto [nearestName, relativeTransform]
                                = anim->getNearestBoneAttachment(*worldTransform, nearestBoneOffsetScale);
                            resolvedBoneName = std::move(nearestName);
                            resolvedTransform = relativeTransform;
                            resolvedAutoTransform = false;
                        }
                        anim->addEffect(model, effectId, loop, resolvedBoneName, particleTexture, useAmbientLight,
                            resolvedAutoTransform, resolvedTransform);
                    },
                    "addVfxAction");
            }
            else
            {
                context.mLuaManager->addAction(
                    [object = Object(object), model = std::string(model)] {
                        MWRender::Animation* anim = getMutableAnimationOrThrow(object);
                        anim->addEffect(model, "");
                    },
                    "addVfxAction");
            }
        };

        api["removeVfx"] = [context](const SelfObject& object, std::string_view effectId) {
            context.mLuaManager->addAction(
                [object = Object(object), effectId = std::string(effectId)] {
                    MWRender::Animation* anim = getMutableAnimationOrThrow(object);
                    anim->removeEffect(effectId);
                },
                "removeVfxAction");
        };

        api["removeAllVfx"] = [context](const SelfObject& object) {
            context.mLuaManager->addAction(
                [object = Object(object)] {
                    MWRender::Animation* anim = getMutableAnimationOrThrow(object);
                    anim->removeEffects();
                },
                "removeVfxAction");
        };

        return LuaUtil::makeReadOnly(api);
    }

    sol::table initWorldVfxBindings(const Context& context)
    {
        sol::table api(context.mLua->unsafeState(), sol::create);

        api["remove"] = [context](std::string vfxId) {
            context.mLuaManager->addAction(
                [vfxId = std::move(vfxId)] { MWBase::Environment::get().getWorld()->removeEffect(vfxId); },
                "openmw.vfx.remove");
        };

        api["spawn"]
            = [context](std::string_view model, const osg::Vec3f& worldPos, sol::optional<sol::table> options) {
                  if (options)
                  {
                      bool magicVfx = options->get_or("mwMagicVfx", true);
                      std::string texture = options->get_or<std::string>("particleTextureOverride", "");
                      float scale = options->get_or("scale", 1.f);
                      std::string vfxId = options->get_or<std::string>("vfxId", "");
                      bool loop = options->get_or("loop", false);
                      bool useAmbientLight = options->get_or("useAmbientLight", true);
                      context.mLuaManager->addAction(
                          [model = VFS::Path::Normalized(model), texture = std::move(texture), worldPos, scale,
                              magicVfx, useAmbientLight, vfxId = std::move(vfxId), loop]() {
                              MWBase::Environment::get().getWorld()->spawnEffect(
                                  model, texture, worldPos, scale, magicVfx, useAmbientLight, vfxId, loop);
                          },
                          "openmw.vfx.spawn");
                  }
                  else
                  {
                      context.mLuaManager->addAction(
                          [model = VFS::Path::Normalized(model), worldPos]() {
                              MWBase::Environment::get().getWorld()->spawnEffect(model, "", worldPos, 1.f);
                          },
                          "openmw.vfx.spawn");
                  }
              };

        return api;
    }
}
