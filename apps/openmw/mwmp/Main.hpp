#ifndef OPENMW_MWMP_MAIN_HPP
#define OPENMW_MWMP_MAIN_HPP

#include <cstdint>
#include <deque>
#include <filesystem>
#include <memory>
#include <optional>
#include <components/openmw-mp/PlayerAppearance.hpp>
#include <osg/Vec3f>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>
#include <components/openmw-mp/RuntimeContentBootstrapGate.hpp>
#include <components/openmw-mp/PlayerCrimeState.hpp>
#include <components/openmw-mp/CrimeInteraction.hpp>
#include <components/openmw-mp/GuardArrest.hpp>
#include <components/openmw-mp/SemanticService.hpp>
#include <components/openmw-mp/ServerLuaPackageTransfer.hpp>
#include <components/openmw-mp/Packets/System/PacketGameSettings.hpp>
#include <components/openmw-mp/Packets/System/PacketHandshake.hpp>

namespace MWWorld { class Ptr; }
namespace Files { class Collections; }
namespace Compiler { class Extensions; }

namespace mwmp
{
    // Forward declarations — full definitions in PacketHandshake.hpp
    struct CharacterEntry;
    class NetworkClient;
    class Protocol;
    class PlayerSync;
    class PlayerList;
    class ActorSync;
    class CellSync;
    class ObjectSync;
    class WorldObjectSync;
    class WorldStateSync;
    class ChatWindow;
    class MpNetworkBridge;
    class RecordCreationManager;
    class AlchemyCreationManager;
    class EnchantingCreationManager;
    class RelationshipManager;
    class SpellmakingManager;

    // -----------------------------------------------------------------------
    // Main — singleton that owns every multiplayer subsystem.
    //
    // Lifecycle (called from engine.cpp when BUILD_MULTIPLAYER is defined):
    //   Main::init(host, port)   — construct subsystems, connect
    //   Main::get().frame(dt)    — called every engine frame
    //   Main::destroy()          — tear down, disconnect
    //
    // Access subsystems through Main::get().getXxx().
    // -----------------------------------------------------------------------
    class Main
    {
    public:
        // Singleton access
        static Main& get();
        static bool  isInitialised();

        // Lifecycle
        static bool init   (const std::string& host, uint16_t port,
                            const std::string& playerName,
                            const std::string& passwordHash,
                            bool isRegistration = false,
                            bool useKeypair     = true,
                            const std::string& autoCharacterName = {},
                            bool compileAllScripts = false,
                            bool compileAllDialogue = false,
                            const Compiler::Extensions* compilerExtensions = nullptr,
                            int warningsMode = 1,
                            const std::string& serverPasswordHash = {});
        static void destroy();

        // Per-frame update — call from engine frame loop
        void frame(float dt);
        void postMechanicsUpdate();
        void postWorldUpdate();
        void postViewerUpdateTraversal();

        // Subsystem accessors
        NetworkClient&  getNetworking()     { return *mClient; }
        Protocol&       getProtocol()       { return *mProtocol; }
        PlayerSync&     getPlayerSync()     { return *mPlayerSync; }
        PlayerList&     getPlayerList()     { return *mPlayerList; }
        ActorSync&      getActorSync()      { return *mActorSync; }
        CellSync&       getCellSync()       { return *mCellSync; }
        ObjectSync&     getObjectSync()     { return *mObjectSync; }
        WorldObjectSync& getWorldObjectSync() { return *mWorldObjectSync; }
        WorldStateSync& getWorldStateSync() { return *mWorldStateSync; }
        ChatWindow& getChatWindow() { return *mChatWindow; }
        MpNetworkBridge& getNetworkBridge() { return *mNetworkBridge; }
        RecordCreationManager& getRecordCreationManager() { return *mRecordCreationManager; }
        AlchemyCreationManager& getAlchemyCreationManager() { return *mAlchemyCreationManager; }
        RelationshipManager& getRelationshipManager() { return *mRelationshipManager; }
        SpellmakingManager& getSpellmakingManager() { return *mSpellmakingManager; }
        EnchantingCreationManager& getEnchantingCreationManager() { return *mEnchantingCreationManager; }
        bool hasChatWindow() const { return mChatWindow != nullptr; }
        GuardArrestMode getGuardArrestMode() const { return mGuardArrestMode; }

        // Connection state queries used by the character-selection flow.
        bool               isWorldReady()          const { return mWorldReady; }
        const std::string& getRejectReason()        const { return mRejectReason; }
        const std::string& getPlayerName()          const { return mPlayerName; }
        bool               isNewCharacter()         const { return mIsNewCharacter; }
        bool               isCharacterDataReady()   const { return mCharacterDataReady; }
        bool               isKeypairLinked()        const { return mIsLinked; }
        const std::string& getLocalPublicKey()       const { return mLocalPublicKey; }
        static void        setStaticKeysDir(const std::filesystem::path& dir);
        static void        setFileCollections(const Files::Collections* collections);
        const std::string& getCharSelectError()      const { return mCharSelectError; }
        void               clearCharSelectError()          { mCharSelectError.clear(); }
        bool               isDeleteCharResponseReady() const { return mDeleteCharResponseReady; }
        const PacketDeleteCharResponse& getDeleteCharResponse() const { return mDeleteCharResponse; }
        void               clearDeleteCharResponse()  { mDeleteCharResponseReady = false; }
        const std::string& getSpawnCell()            const { return mSpawnCell; }
        const std::string& getCharacterName()        const { return mCharacterName; }
        float              getSpawnX()    const { return mSpawnPos[0]; }
        float              getSpawnY()    const { return mSpawnPos[1]; }
        float              getSpawnZ()    const { return mSpawnPos[2]; }
        float              getSpawnRotX() const { return mSpawnRot[0]; }
        float              getSpawnRotY() const { return mSpawnRot[1]; }
        float              getSpawnRotZ() const { return mSpawnRot[2]; }

        // Character list received after handshake — used to populate CharacterSelectDialog.
        const std::vector<CharacterEntry>& getCharacterList() const { return mCharacterList; }
        /// Called by CharacterSelectDialog to arm the chargen-completion watcher.
        void               startWatchingCharGen()          { mCharGenWatching = true; }
        bool               isNetworkDisconnected()  const;
        // Returns true while a GNS connection is alive (in-lobby or in-world)
        static bool        isConnected();
        void previewAppearance(const std::optional<PlayerAppearance>& appearance);
        bool hasAppearancePreview() const { return mAppearancePreview.has_value(); }
        // Gracefully disconnect; safe to call from any thread context
        void               disconnect(const std::string& reason = "Client disconnect");
        void               sendCharacterSelect(const std::string& charName, bool isNew);
        bool               enterSelectedCharacterWorld(bool allowNewCharacterUi);
        void               sendActorCombatRequest(const MWWorld::Ptr& victim, float damage, bool healthDamage,
            bool knocked, const osg::Vec3f& hitPos, int attackType, float attackStrength);
        void               sendActorNpcPlayerHit(uint32_t victimGuid, const MWWorld::Ptr& npcAttacker, float damage,
            bool healthDamage, bool isDead, int attackType);
        bool requestCrimeMutation(CrimeMutationKind kind, std::int64_t value, std::string source);
        bool requestCrimeInteraction(CrimeInteractionKind kind, const MWWorld::Ptr& target);
        void beginGuardArrestDialogue(const MWWorld::Ptr& guard);
        void endGuardArrestDialogue();
        bool hasGuardArrestDialogueContext() const { return mGuardArrestDialogue.active; }
        bool requestGuardArrest(GuardArrestAction action);
        bool reportGuardArrestReach(const MWWorld::Ptr& guard, std::uint32_t offenderGuid);
        void receiveGuardArrestPrompt(const GuardArrestReach& prompt);

        // Restored chargen data — populated from PacketCharacterData after character selection
        const std::string& getRestoredRace()      const { return mRestoredRace; }
        const std::string& getRestoredHeadMesh()  const { return mRestoredHeadMesh; }
        const std::string& getRestoredHairMesh()  const { return mRestoredHairMesh; }
        bool               getRestoredIsMale()    const { return mRestoredIsMale; }
        const std::string& getRestoredClassId()   const { return mRestoredClassId; }
        const std::string& getRestoredClassName() const { return mRestoredClassName; }
        const std::string& getRestoredClassData() const { return mRestoredClassData; }
        const std::string& getRestoredBirthSign() const { return mRestoredBirthSign; }

    private:
        Main();
        ~Main();
        Main(const Main&)            = delete;
        Main& operator=(const Main&) = delete;

        void registerProtocolHandlers();
        void handleChallenge(const uint8_t* data, size_t size);
        void onConnected();
        void onDisconnected();
        void tryAutoSelectCharacter();
        void tryAutoEnterWorld();
        void tryFinalizePendingCharacterData();
        void tryActivateServerLuaPackages();
        void finalizeCharacterData(PacketCharacterData characterData);
        void failRuntimeContentBootstrap(std::string error);
        void failServerLuaPackageBootstrap(std::string error);
        void clearServerLuaPackageSession();
        void applySelectedCharacterSpawn(const std::string& spawnCell, const char* context);
        bool captureCurrentChargenData(const char* context);
        std::string currentChargenDataKey();
        void sendChargenUpdate(bool complete, const char* reason, bool includeInventoryAndEquipment);
        void pollChargenAppearance(float dt);
        void sendNextCrimeMutation();
        void finishCrimeMutation(std::string_view requestId, bool accepted, CrimeError error);
        void finishGuardArrest(const GuardArrestResult& result);

        static Main* sInstance;

        std::unique_ptr<NetworkClient>  mClient;
        std::unique_ptr<Protocol>       mProtocol;
        std::unique_ptr<PlayerSync>     mPlayerSync;
        std::unique_ptr<PlayerList>     mPlayerList;
        std::unique_ptr<ActorSync>      mActorSync;
        std::unique_ptr<CellSync>       mCellSync;
        std::unique_ptr<ObjectSync>     mObjectSync;
        std::unique_ptr<WorldObjectSync> mWorldObjectSync;
        std::unique_ptr<WorldStateSync> mWorldStateSync;
        std::unique_ptr<ChatWindow> mChatWindow;
        std::unique_ptr<MpNetworkBridge> mNetworkBridge;
        std::unique_ptr<RecordCreationManager> mRecordCreationManager;
        std::unique_ptr<AlchemyCreationManager> mAlchemyCreationManager;
        std::unique_ptr<EnchantingCreationManager> mEnchantingCreationManager;
        std::unique_ptr<SpellmakingManager> mSpellmakingManager;
        std::unique_ptr<RelationshipManager> mRelationshipManager;

        std::string mPlayerName;
        std::string mResolvedContentFingerprint;
        bool        mWorldReady           = false;
        bool        mIsNewCharacter       = true;
        std::optional<PlayerAppearance> mAppearancePreview;
        bool        mHasSavedSpellbook     = false;
        int64_t     mCharacterId          = 0;
        std::string mCharacterName;       ///< selected character slot name (may differ from login name)
        bool        mCharacterDataReady   = false;
        bool        mCompileAllScriptsAfterBootstrap = false;
        bool        mCompileAllDialogueAfterBootstrap = false;
        bool        mBootstrapCompilationComplete = false;
        RuntimeContentBootstrapGate<PacketCharacterData> mRuntimeContentBootstrapGate;
        AuthoritativeStateBootstrapGate<PacketCharacterData> mAuthoritativeStateBootstrapGate;
        serverlua::PackageTransfer mServerLuaPackageTransfer;
        bool        mServerLuaPackagesStaged = false;
        bool        mServerLuaCleanupPending = false;
        const Compiler::Extensions* mCompilerExtensions = nullptr;
        int         mCompilerWarningsMode = 1;
        std::string mCharSelectError;
        bool                     mDeleteCharResponseReady = false;
        PacketDeleteCharResponse mDeleteCharResponse;
        bool        mIsLinked             = false; ///< true if this server knows our keypair
        std::string mLocalPublicKey;               ///< base64 public key for current server
        std::vector<CharacterEntry> mCharacterList;
        bool        mCharGenWatching  = false;
        float       mCharGenAppearanceSyncTimer = 0.f;
        std::string mLastCharGenDataKey;
        std::string mSpawnCell;
        float       mSpawnPos[3] = {0.f, 0.f, 0.f};
        float       mSpawnRot[3] = {0.f, 0.f, 0.f};
        std::string mPasswordHash;
        std::string mServerPasswordHash;
        bool        mIsRegistration = false;
        bool        mUseKeypair          = true;
        std::string mAutoCharacterName;
        bool        mAutoCharacterSelectSent = false;
        bool        mAutoEnterPending = false;
        bool        mAutoEnterAllowNewCharacterUi = false;
        bool        mUnexpectedDisconnect = false; ///< set by onDisconnected when world was ready; polled on main thread
        std::string mHost;
        uint16_t    mPort           = 25565;
        std::string mRejectReason;
        GuardArrestMode mGuardArrestMode = GuardArrestMode::Combat;
        std::deque<CrimeMutationRequest> mPendingCrimeMutations;
        std::string mCrimeMutationInFlight;
        std::string mCrimeMutationRequestPrefix;
        std::uint64_t mNextCrimeMutationRequest = 1;
        struct GuardArrestDialogueContext
        {
            bool active = false;
            std::string cellId;
            ActorInstanceId actorNetId = 0;
            std::uint32_t migrationGeneration = 0;
        };
        GuardArrestDialogueContext mGuardArrestDialogue;
        std::unordered_map<std::string, GuardArrestAction> mPendingGuardArrestRequests;

        // Chargen restore data (returning players)
        std::string mRestoredRace;
        std::string mRestoredHeadMesh;
        std::string mRestoredHairMesh;
        ESM::NpcAppearance mRestoredAppearance;
        bool        mRestoredIsMale    = true;
        std::string mRestoredClassId;
        std::string mRestoredClassName;
        std::string mRestoredBirthSign;
        std::string mRestoredClassData;
    };

} // namespace mwmp

#endif // OPENMW_MWMP_MAIN_HPP
