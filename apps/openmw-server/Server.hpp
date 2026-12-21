#ifndef OPENMW_SERVER_SERVER_HPP
#define OPENMW_SERVER_SERVER_HPP

#include "ServerLuaPackageSendQueue.hpp"
#include <components/openmw-mp/Base/ActorAttackHandoff.hpp>
#include <components/openmw-mp/Base/ActorAuthorityTransfer.hpp>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <deque>
#include <functional>
#include <filesystem>
#include <map>
#include <mutex>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <memory>
#include <utility>
#include <vector>
#include <atomic>

#include <steam/isteamnetworkingsockets.h>
#include <steam/isteamnetworkingutils.h>
#include <steam/steamnetworkingsockets.h>

#include <components/openmw-mp/Base/BaseActor.hpp>
#include <components/openmw-mp/Base/BaseObject.hpp>
#include <components/openmw-mp/Base/BasePlayer.hpp>
#include <components/openmw-mp/Base/ActorSyncProtocol.hpp>
#include <components/openmw-mp/Base/DynamicRecord.hpp>
#include <components/openmw-mp/NetworkMessages.hpp>
#include <components/openmw-mp/Packets/Object/PacketDoorState.hpp>
#include <components/openmw-mp/Records/DynamicRecordTypes.hpp>

#include "LuaServerContext.hpp"
#include "InventoryReconciliation.hpp"
#include "InventoryProfile.hpp"
#include "AdminHttpServer.hpp"
#include "AdminMutationQueue.hpp"
#include "MasterServerClient.hpp"
#include "MechanicsSnapshotRegistry.hpp"
#include "CollisionCellOwnership.hpp"
#include "CrimeWitnessBuilder.hpp"
#include "LiveObservationRuntime.hpp"
#include "PlayerDatabase.hpp"
#include "ServerContentRegistry.hpp"
#include "ServerLuaPackageRegistry.hpp"
#include <optional>

namespace mwmp
{

class ServerCollisionWorld;
struct CrimeSemanticResult;

// ---------------------------------------------------------------------------
// ConnectedClient — server-side representation of one connected player.
// ---------------------------------------------------------------------------
struct ConnectedClient
{
    HSteamNetConnection conn   = k_HSteamNetConnection_Invalid;
    uint32_t            guid   = 0;
    std::string         loginName; ///< account username — used for auth and duplicate-session checks
    std::string         name;      ///< display name — nickname if set, else character slot name
    std::string         slotName;  ///< permanent character slot name (DB key) — never changes
    std::string         nickname;  ///< cosmetic override; empty = use slotName
    BasePlayer          player;
    std::unordered_map<ActorInstanceId, int> dialogueDisposition;
    bool                handshakeComplete    = false; ///< auth passed, CharacterList sent
    bool                charSelectComplete   = false; ///< player chose a character, in-world
    bool                dbChargenCompletePending = false; ///< clear DB is_new after first world sync
    int64_t             dbAccountId          = 0;   ///< PlayerDatabase accounts.id
    int64_t             dbCharacterId        = 0;   ///< PlayerDatabase characters.id, 0 if not set
    BasePlayer          restoredStatsSnapshot;
    bool                hasRestoredStatsSnapshot = false;
    bool                acceptedPlayerStatsThisSession = false;
    uint64_t            playerStatsRestoreGuardUntilMs = 0;
    uint64_t            playerDeathRestoreGuardUntilMs = 0;
    std::vector<Item>   restoredInventorySnapshot;
    std::array<EquipmentItem, BasePlayer::NUM_EQUIPMENT_SLOTS> restoredEquipmentSnapshot{};
    bool                hasRestoredInventorySnapshot = false;
    bool                hasRestoredEquipmentSnapshot = false;
    bool                acceptedPlayerInventoryThisSession = false;
    uint64_t            inventoryRevision = 0;
    std::vector<std::string> restoredSpellbookSnapshot;
    bool                hasRestoredSpellbookSnapshot = false;
    bool                acceptedPlayerSpellbookThisSession = false;
    uint64_t            spellbookRevision = 0;
    uint64_t            playerSpellbookRestoreGuardUntilMs = 0;
    uint64_t            lastPlayerSpellbookRestoreCorrectionLogMs = 0;
    uint64_t            runtimeRecordRateWindowStartMs = 0;
    std::size_t         runtimeRecordRequestsInWindow = 0;
    /// Post-award alchemy skill state while a server-authoritative skill
    /// progression push is still waiting for the client to catch up. Incoming
    /// client stats below these values are stale and get rejected instead of
    /// clobbering the award.
    struct AlchemySkillSyncGuard
    {
        float skillBase = 0.f;
        float skillProgress = 0.f;
        int level = 0;
        float levelProgress = 0.f;
    };
    std::optional<AlchemySkillSyncGuard> alchemySkillSyncGuard;
    /// Same guard for the server-authoritative Enchant skill award.
    struct EnchantSkillSyncGuard
    {
        float skillBase = 0.f;
        float skillProgress = 0.f;
        int level = 0;
        float levelProgress = 0.f;
    };
    std::optional<EnchantSkillSyncGuard> enchantSkillSyncGuard;
    bool                acceptedPlayerEquipmentThisSession = false;
    struct ProjectileRecoveryCredit
    {
        std::string refId;
        uint64_t expiresAtMs = 0;
    };
    std::deque<ProjectileRecoveryCredit> projectileRecoveryCredits;
    std::string pendingRangedProjectileRefId;
    uint64_t            playerInventoryRestoreGuardUntilMs = 0;
    uint64_t            playerEquipmentRestoreGuardUntilMs = 0;
    uint64_t            lastPlayerInventoryRestoreCorrectionLogMs = 0;
    uint64_t            lastPlayerInventoryInstanceCorrectionLogMs = 0;
    InventoryProfile    inventoryProfile;
    uint64_t            lastPlayerEquipmentRestoreCorrectionLogMs = 0;
    uint64_t            lastPlayerEquipmentInstanceCorrectionLogMs = 0;
    using PendingInventoryTransfer = mwmp::PendingInventoryTransfer;
    std::vector<PendingInventoryTransfer> pendingInventoryTransfers;
    bool                pendingScriptedTeleportAck = false;
    Position            scriptedTeleportTarget;
    uint64_t            scriptedTeleportGuardUntilMs = 0;
    uint64_t            lastScriptedTeleportRejectLogMs = 0;
    std::unordered_map<std::string, uint64_t> lastUnknownActorLogMs;

    // Ed25519 challenge-response state (valid between receiving PacketHandshake
    // with a publicKey and receiving PacketChallengeResponse)
    uint8_t             pendingChallenge[32] = {};
    std::string         pendingPublicKey;           ///< base64 public key being challenged

    // Per-player key/value store — set/get from Lua scripts via player:setData/getData().
    std::unordered_map<std::string, std::string> scriptData;

    std::unordered_set<std::string> loadedActorCells; ///< empty falls back to player.cell
    uint32_t loadedActorCellsSequence = 0;
    std::string crimePursuitReissueHandledCell;
    uint64_t lastGuardCrimeScanMs = 0;
    uint64_t crimeEnforcementRespawnGraceUntilMs = 0;
    uint32_t actorSyncProtocolVersion = ActorSyncProtocolVersionV1;
    std::unordered_set<ActorInstanceId> actorV2IdentitySent;
    std::unordered_set<ActorInstanceId> actorV2IdentityAcked;
    std::unordered_map<ActorInstanceId, std::string> actorAuthorityLeaseStateSent;
    std::unordered_map<ActorInstanceId, uint64_t> actorV2LastSentMs;
    std::unordered_map<ActorInstanceId, std::size_t> actorV2MissingIdentityByNetIdWindow;
    uint64_t actorV2NextOnDemandIdentityMs = 0;
    uint64_t actorV2DiagnosticsLastLogMs = 0;
    std::size_t actorV2IdentitySentWindow = 0;
    std::size_t actorV2IdentityAckedWindow = 0;
    std::size_t actorV2SnapshotsSentWindow = 0;
    std::size_t actorV2BytesSentWindow = 0;
    std::size_t actorV2PresentationSentWindow = 0;
    std::size_t actorV2PresentationBytesSentWindow = 0;
    std::size_t actorV2AttackSentWindow = 0;
    std::size_t actorV2AttackSuppressedUntilIdentityKnownWindow = 0;
    std::size_t actorV2PresentationSuppressedUntilIdentityKnownWindow = 0;
    std::size_t actorV2DeferredWindow = 0;
    std::size_t actorV2PositionSuppressedUntilIdentityKnownWindow = 0;
    std::size_t actorV2TierCounts[5] = {};
};

class PacketPlayerDeath;
class PacketHandshakeResponse;

// ---------------------------------------------------------------------------
// MPServer — dedicated multiplayer server.
//
// Run lifecycle:
//   MPServer server(25565);
//   server.run();          ← blocks; call requestStop() from signal handler
//   server.shutdown();
// ---------------------------------------------------------------------------
class MPServer
{
public:
    explicit MPServer(uint16_t port);
    ~MPServer();

    MPServer(const MPServer&)            = delete;
    MPServer& operator=(const MPServer&) = delete;

    // Main loop — returns when requestStop() is called
    void run();
    void requestStop() { mRunning = false; }
    void shutdown();

    // ── Script-facing public API ──────────────────────────────────────────

    // Seconds of real time since server start.
    double getUptime() const;

    // Send a chat message from the "Server" sender to all or one player.
    void broadcastServerMessage(const std::string& text);
    void broadcastNameColorMessage(const std::string& text);
    void broadcastServerMessageToCell(const std::string& cellId, const std::string& text);
    void sendServerMessage(uint32_t guid, const std::string& text);
    void relayPlayerChat(uint32_t guid, const std::string& text);
    bool playSpeech(uint32_t guid, const std::string& soundPath);
    bool setPlayerVehicleState(
        uint32_t guid, bool active, const std::string& profileId = std::string(), uint32_t parkedObjectMpNum = 0,
        mwmp::VehicleOccupantRole occupantRole = mwmp::VehicleOccupantRole::Driver,
        uint32_t driverGuid = 0, uint8_t seatIndex = 0);
    bool killPlayer(uint32_t guid, const std::string& deathMessage = std::string());
    void broadcastLuaEvent(uint32_t pid, const std::string& eventName, const std::string& eventData);
    void broadcastLuaEventToCell(
        const std::string& cellId, uint32_t pid, const std::string& eventName, const std::string& eventData);
    void sendLuaEvent(uint32_t guid, uint32_t pid, const std::string& eventName, const std::string& eventData);
    void broadcastLuaStorage(
        LuaStorageAction action, const std::string& section, const std::vector<LuaStorageEntry>& entries);
    void sendLuaStorage(uint32_t guid, LuaStorageAction action,
        const std::string& section, const std::vector<LuaStorageEntry>& entries);
    void broadcastGameSettingsToAllPlayers();
    void broadcastGameSettingsToCell(const std::string& cellId);
    void sendGameSettingsToPlayer(uint32_t guid);
    bool teleportPlayer(uint32_t guid, const std::string& cellId, const Position& position,
        const Velocity& launchVelocity = {});
    bool upsertPlayerMark(uint32_t guid, const PlayerMark& mark);
    bool deletePlayerMark(uint32_t guid, std::string_view name);
    bool mutatePlayerBounty(uint32_t guid, CrimeMutationKind kind, std::int64_t value,
        const std::string& requestId, const std::string& source = "server_lua");
    bool mutatePlayerFaction(uint32_t guid, FactionMutationKind kind, const std::string& factionId,
        std::int64_t value, const std::string& requestId, const std::string& source = "server_lua");

    // Disconnect a player by guid with a reason string.
    void kickClient(uint32_t guid, const std::string& reason);

    /// Set (or clear with "") the cosmetic nickname for a connected player.
    /// Updates c.name, c.player.name, persists to DB, broadcasts PacketPlayerBaseInfo.
    void setPlayerNickname(uint32_t guid, const std::string& nickname);
    bool setPlayerAppearance(
        uint32_t guid, int64_t characterId, const PlayerAppearance& appearance, std::string& error);

    // World time accessors.
    float getWorldHour() const  { return mWorld.gameHour; }
    void setWorldHour(float hour);

    // Look up a live client by guid. Returns nullptr if not found / disconnected.
    ConnectedClient* findClientByGuid(uint32_t guid);
    bool grantPlayerInventoryItem(uint32_t guid, const std::string& refId, int count);
    bool ensurePlayerInventoryItem(uint32_t guid, const std::string& refId);
    WorldItemTakeError pickupPlacedObject(uint32_t guid, uint32_t mpNum, const std::string& inventoryRefId);
    bool placeObject(const std::string& refId, int count, const std::string& cellId, const Position& position);
    bool removePlacedObjectByMpNum(uint32_t mpNum, const std::string& cellId);
    bool spawnActor(
        const std::string& refId, uint32_t refNum, uint32_t mpNum, const std::string& cellId, const Position& position,
        bool persistent = true, uint32_t authorityGuid = 0);
    bool removeActor(uint32_t mpNum, const std::string& cellId);
    bool teleportActor(ActorInstanceId actorId, const std::string& cellId, const Position& position,
        uint32_t expectedScriptOwner = 0);
    bool removeGameObject(uint32_t mpNum, const std::string& cellId);
    bool resetCellStateForTesting(const std::string& cellId);
    std::size_t resetAllCellStatesForTesting();
    bool upsertDynamicRecord(const std::string& recordType, const std::string& recordId, const std::string& data,
        const std::string& recordScope, bool persistent, const std::string& authoringMode = "generated");
    bool removeDynamicRecord(const std::string& recordType, const std::string& recordId);
    bool setDynamicRecordDependencies(
        const std::string& recordType, const std::string& recordId, const std::vector<std::string>& dependencyRecordIds);
    bool hasStaticNpcRecord(std::string_view recordId) const;
    std::vector<DynamicRecordCatalogEntry> listDynamicRecordCatalog();
    std::optional<DynamicRecordCatalogEntry> getDynamicRecordInfo(
        std::string_view recordType, std::string_view recordId);
    std::vector<DynamicRecordCatalogEntry> collectGeneratedDynamicRecordGcCandidates(
        const std::optional<std::string>& recordType = std::nullopt,
        const std::optional<bool>& persistent = std::nullopt);
    std::vector<DatabaseTableInfo> listBrowsableTables();
    std::optional<DatabaseBrowsePage> browseDatabaseTable(
        std::string_view tableName, int64_t offset = 0, int64_t limit = 100);
    std::optional<std::string> loadCharacterLuaStorageValue(
        int64_t characterId, std::string_view storageNamespace, std::string_view key);
    bool saveCharacterLuaStorageValue(
        int64_t characterId, std::string_view storageNamespace, std::string_view key, std::string_view value);
    bool deleteCharacterLuaStorageValue(int64_t characterId, std::string_view storageNamespace, std::string_view key);

    // Iterate all fully-connected (post-handshake) players.
    // Used by script bindings to build the mp.getPlayers() table.
    template<typename Fn>
    void forEachPlayer(Fn&& fn)
    {
        for (auto& [conn, client] : mClients)
            if (client.handshakeComplete)
                fn(client);
    }

    // Number of fully-connected players.
    int getPlayerCount() const;

    // ── Master server configuration (call before run()) ───────────────────
    void setServerName       (const std::string& n) { mServerName        = n; }
    void setServerPasswordHash(std::string hash) { mServerPasswordHash = std::move(hash); }
    void setMasterUrl        (const std::string& u) { mMasterUrl         = u; }
    void setLauncherProfile(const std::string& value) { mLauncherProfile = value; }
    void setGameMode         (const std::string& m) { mGameMode          = m; }
    void setLanAddress       (const std::string& a) { mLanAddress        = a; }
    void setPasswordProtected(bool v)               { mPasswordProtected = v; }
    void setDbPath           (const std::string& p) { mDbPath            = p; }
    void setSpawnCell        (const std::string& c) { mDefaultSpawnCell  = c; }
    void setMaxPlayers       (int n)                { mMaxPlayersConfig   = n; }
    void setMaxCharsPerAccount(int n)               { mMaxCharsPerAccount = n; }
    void setActorAuthorityExteriorRadius(int radius)
    {
        mActorAuthorityExteriorRadius = std::clamp(radius, 0, 16);
    }
    void setActorAuthorityStickyMs(int milliseconds)
    {
        mActorAuthorityStickyMs = std::max(milliseconds, 0);
    }
    void setActorAuthorityPreferExactCell(bool prefer) { mActorAuthorityPreferExactCell = prefer; }
    void setContentRegistryConfig(ServerContentRegistry::Config config)
    {
        mContentRegistryConfig = std::move(config);
    }
    void setServerLuaPackageRoot(std::filesystem::path root) { mServerLuaPackageRoot = std::move(root); }

private:
    // ── GNS callbacks ─────────────────────────────────────────────────────
    static MPServer* sInstance;
    static void staticConnectionStatusChanged(SteamNetConnectionStatusChangedCallback_t* info);
    void onConnectionStatusChanged(SteamNetConnectionStatusChangedCallback_t* info);

    // ── Per-frame update ──────────────────────────────────────────────────
    void tick(float dt);
    void processIncomingMessages();

    // ── Client management ─────────────────────────────────────────────────
    void onClientConnected   (HSteamNetConnection conn);
    void onClientDisconnected(HSteamNetConnection conn, const std::string& reason);

    // ── Packet dispatch ───────────────────────────────────────────────────
    void onClientMessage(ConnectedClient& client, const uint8_t* data, size_t size);

    // ── Packet handlers ───────────────────────────────────────────────────
    void handleHandshake          (ConnectedClient& c, const uint8_t* data, size_t size);
    void populateRuntimeManifest  (PacketHandshakeResponse& response) const;
    void sendServerLuaPackages(HSteamNetConnection connection);
    void pumpServerLuaPackages();
    void handleCharacterSelect    (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleChallengeResponse  (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleLinkKeyRequest     (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleUnlinkKeyRequest   (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleDeleteCharRequest  (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerCharGen    (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerBaseInfo   (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerPosition   (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerCellChange (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerLoadedCells(ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerEquipment  (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerAnimFlags  (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerAnimPlay   (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerAttack     (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerCast       (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerInventory  (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerSpellbook  (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerFaction    (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerBounty     (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerTopic      (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleRecordCreateRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleAlchemyRequest   (ConnectedClient& c, const uint8_t* data, size_t size);
    int relationshipBase(ConnectedClient&, ActorInstanceId, int contentBase);
    void sendRelationships(ConnectedClient&);
    void handlePersuasionRequest(ConnectedClient&, const uint8_t*, size_t);
    void handleSpellmakingRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleEnchantingRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerJournal    (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerStatsDynamic(ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerDeath      (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerResurrect  (ConnectedClient& c, const uint8_t* data, size_t size);
    void handlePlayerVehicleRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void announcePlayerDeath(const ConnectedClient& victim, const PacketPlayerDeath& pkt);
    void handleChatMessage      (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleLuaEvent         (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleObjectPlace      (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleWorldItemTakeRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void takeWorldItem(ConnectedClient& c, const WorldItemTakeRequest& request,
        const std::string& inventoryRefId, WorldItemTakeResult* scriptResult);
    void handleInventoryTakeRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleInventoryTakeBatchRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleInventoryPutRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleBarterRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleCrimeInteractionRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleGuardArrest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleObjectDelete     (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleObjectMove       (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleContainer        (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleDoorState        (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleWeather          (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorList        (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorPosition    (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorPositionV2  (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleMechanicsSnapshot(ConnectedClient& c, const uint8_t* data, size_t size);
    void processWerewolfExposure(
        ConnectedClient& c, const AcceptedMechanicsSnapshot& offender, bool isWerewolf,
        std::uint64_t observedAtMs);
    void handleActorPresentationV2(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorIdentityAck (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorAuthorityTransfer(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorAnimFlags   (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorAnimPlay    (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorAttack      (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorAttackV2    (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorSpeech      (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorCast        (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorCellChange  (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorDeath       (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorEquipment   (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorStatsDynamic(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorAI          (ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorCombatRequest(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleActorCombatResult(ConnectedClient& c, const uint8_t* data, size_t size);
    void handleCorpseDispose(ConnectedClient& c, const uint8_t* data, size_t size);


// ── Broadcast helpers ─────────────────────────────────────────────────
    void broadcastToAll(const std::vector<uint8_t>& data,
                        HSteamNetConnection except = k_HSteamNetConnection_Invalid,
                        bool reliable = true);
    void sendTo        (HSteamNetConnection conn,
                        const std::vector<uint8_t>& data,
                        bool reliable = true);
    void broadcastToCell(const std::string& cellId,
                         const std::vector<uint8_t>& data,
                         HSteamNetConnection except = k_HSteamNetConnection_Invalid,
                         bool reliable = true);
    void broadcastActorToCell(const std::string& cellId,
                              const std::vector<uint8_t>& data,
                              HSteamNetConnection except = k_HSteamNetConnection_Invalid,
                              bool reliable = true);
    EResult sendPacketOnConfiguredLane(HSteamNetConnection conn,
                                       const std::vector<uint8_t>& data,
                                       int flags);

    // ── Validation ────────────────────────────────────────────────────────
    bool validateMovement(const ConnectedClient& c, const BasePlayer& proposed) const;
    void updateCollisionInterest(ConnectedClient& client);
    void releaseCollisionInterest(uint32_t playerGuid);
    void applyCollisionOwnershipTransition(const CollisionCellOwnership::Transition& transition);
    struct LiveObservationDiagnostic
    {
        ActorInstanceId observerActorNetId = 0;
        std::string observerRefId;
        std::string observerCellId;
        std::uint32_t targetPlayerGuid = 0;
        float distance = 0.f;
        ObservationVector observerPosition;
        ObservationVector targetPosition;
        ObservationVector rayHitPoint;
        std::string blockerRefId;
        std::uint32_t blockerRefNum = 0;
        float rayHitFraction = 1.f;
        bool blockerHeightfield = false;
        std::uint64_t observerSnapshotAgeMs = 0;
        std::uint64_t targetSnapshotAgeMs = 0;
        ObservationResult result;
    };
    std::vector<LiveObservationDiagnostic> observeNpcCandidates(
        std::uint32_t targetPlayerGuid, std::optional<ActorInstanceId> observerFilter,
        std::string_view eventId, float maximumDistance = -1.f, bool guardsOnly = false);
    CrimeWitnessBuildResult buildLiveCrimeWitnesses(const CrimeWitnessBuildRequest& request);
    void dispatchCrimeReactions(ConnectedClient& offender, const CrimeSemanticResult& result);
    void dispatchOutstandingCrimePursuitsForCell(
        const std::string& cellId, std::int64_t onlyCharacterId = 0);
    void suspendOutstandingCrimePursuitsForCharacterInCell(
        ConnectedClient& offender, const std::string& cellId);
    void clearOutstandingCrimePursuitsForCharacter(ConnectedClient& offender);
    void evaluateGuardCrimeEnforcement(ConnectedClient& offender, std::uint64_t nowMs);
    bool handleObservationDiagnosticCommand(ConnectedClient& requester, std::string_view message);
    bool handleCrimeWitnessDiagnosticCommand(ConnectedClient& requester, std::string_view message);
    float playerBootWeight(const ConnectedClient& player) const;

    struct ActorRegistryRecord;

    // ── Packet builders ───────────────────────────────────────────────────
    std::vector<uint8_t> buildWorldTimePacket()    const;
    std::vector<uint8_t> buildWorldWeatherPacket() const;
    void syncLuaPlayerSnapshot();
    void rebuildLuaActorSnapshot();
    void markLuaActorDirty(const ActorRegistryRecord& record, const std::string& cellId);
    void markLuaActorRemoved(ActorInstanceId actorId);
    void flushLuaActorChanges();
    void syncLuaAuthorityState();
    void sendAuthoritativeInventory(ConnectedClient& c);
    void broadcastInventoryTransferSound(ConnectedClient& c, std::string eventId,
        const std::string& itemRefId, std::uint32_t itemInstanceId, std::int32_t itemCount,
        std::uint64_t inventoryRevision, InventoryTransferMutation mutation,
        InventoryTransferSoundDirection direction);
    void sendAuthoritativeEquipment(
        ConnectedClient& c, bool includeOthers = true, bool includeSelf = true);
    void sendAuthoritativeJournal(ConnectedClient& c);
    void sendAuthoritativeSpellbook(ConnectedClient& c);
    void sendAuthoritativeCrimeState(ConnectedClient& c, std::string requestId = {},
        bool accepted = true, CrimeError error = CrimeError::None);
    void sendAuthoritativeFactionState(ConnectedClient& c, std::string requestId = {},
        bool accepted = true, FactionError error = FactionError::None);
    void sendAuthoritativeTopicState(ConnectedClient& c);
    std::string journalGroupFor(const ConnectedClient& c) const;
    bool shouldShareJournal(const ConnectedClient& source, const ConnectedClient& target) const;
    std::vector<int64_t> journalSourceCharacterIds(const ConnectedClient& c);
    void sendPlayerStateBootstrapToClient(ConnectedClient& receiver);
    void startAdminHttpServer();
    void stopAdminHttpServer();
    void drainPendingAdminMutations();
    AdminHttpServer::Response handleAdminHttpRequest(
        std::string_view action, const std::map<std::string, std::string>& query);
    bool acceptPlacedObject(PlacedObject& object, ConnectedClient* source = nullptr);
    bool suspendPlacedVehicleObject(uint32_t mpNum, PlacedObject& object);
    bool restoreActiveVehicleObject(ConnectedClient& client);
    void releaseVehiclePassengers(ConnectedClient& driver);
    bool reconcileInventoryInstanceIds(ConnectedClient& c, std::vector<Item>& items);
    bool reconcileEquipmentInstanceIds(ConnectedClient& c);
    bool grantInventoryItem(ConnectedClient& c, const std::string& refId, int count);
    bool isAuthoritativeRecordReference(std::string_view refId) const;
    struct CellActorState;
    bool worldMpNumInUse(uint32_t mpNum) const;
    std::optional<uint32_t> reserveWorldMpNum();
    void advanceWorldMpNumPast(uint32_t mpNum);
    void setNextWorldMpNum(uint64_t nextMpNum);
    bool removePlacedObjectAuthoritative(uint32_t mpNum, const std::string& cellId);
    bool removePlacedObjectAuthoritativeAnyCell(uint32_t mpNum, const std::string& preferredCellId);

    struct CellResetSummary
    {
        std::string cellId;
        std::size_t runtimeSpawnedActors = 0;
        std::size_t runtimeVanillaActors = 0;
        std::size_t deadVanillaActors = 0;
        std::size_t disposedVanillaActors = 0;
        std::size_t runtimePlacedObjects = 0;
        std::size_t runtimeContainers = 0;
        std::size_t runtimeDoorStates = 0;
    };

    struct CellResetPlan
    {
        CellResetSummary summary;
        std::vector<ActorRegistryRecord> removedActors;
        std::unordered_set<std::string> resetSuppressedVanillaDeaths;
        std::vector<PlacedObject> placedObjects;
        std::vector<ContainerRecord> containers;
        std::vector<DoorEntry> doors;
    };

    struct WorldResetResult
    {
        bool success = false;
        std::vector<CellResetSummary> cells;
        WorldCellResetDbResult database;
        std::string error;
        double dbMs = 0.0;
        double runtimeMs = 0.0;
        double publishMs = 0.0;
    };

    WorldResetResult resetCellStatesForTesting(
        const std::vector<std::string>& cellIds, bool resetAll);
    std::vector<std::string> collectResettableCellIds();
    CellResetPlan prepareCellResetPlan(const std::string& cellId);
    void persistSpawnedActorIfNeeded(ActorRegistryRecord& record, uint64_t now = 0, bool force = true);
    void deletePersistedSpawnedActor(uint32_t mpNum);
    void sendActorLifecycleEvent(const char* eventName, const BaseActor& actor, bool persistent);
    void sendDynamicRecordsToClient(HSteamNetConnection conn);
    std::unordered_map<std::string, uint64_t> buildGeneratedDynamicRecordCounters(const std::string& prefix) const;
    struct DynamicReferenceCleanupStats
    {
        std::size_t placedObjects = 0;
        std::size_t containers = 0;
        std::size_t containerItems = 0;
        std::size_t doorStates = 0;
        std::size_t inventoryItems = 0;
        std::size_t equipmentItems = 0;
        std::size_t characters = 0;
    };
    DynamicReferenceCleanupStats cleanupDynamicReferences(
        const std::function<bool(std::string_view)>& shouldRemoveRefId,
        bool broadcastLive,
        std::string_view reason);
    std::size_t gcGeneratedDynamicRecordsAfterUnlink(std::string_view reason);
    void scheduleGeneratedDynamicRecordGc(
        std::string_view reason, std::chrono::milliseconds delay = std::chrono::milliseconds(250));
    void flushScheduledGeneratedDynamicRecordGc();
    bool refreshActorAuthorityForCell(
        const std::string& cellId, uint32_t preferredGuid = 0, bool reissueOutstandingPursuits = true);
    void sendActorAuthorityToClient(HSteamNetConnection conn, const std::string& cellId);
    void sendActorStateToClient(HSteamNetConnection conn, const std::string& cellId);
    void sendDurableVanillaLifecycleToClient(
        HSteamNetConnection conn, const std::string& excludedCellId = {});
    void sendActorStateToInterestedClients(const std::string& cellId);
    void sendActorIdentityToClient(HSteamNetConnection conn, const std::string& cellId, CellActorState& cellState);
    void broadcastActorIdentityForCell(const std::string& cellId, CellActorState& cellState,
        HSteamNetConnection except = k_HSteamNetConnection_Invalid);
    void broadcastActorPositionV2ToCell(
        const std::string& cellId, CellActorState& cellState, const ActorList& actorList,
        HSteamNetConnection except = k_HSteamNetConnection_Invalid);
    void broadcastActorPresentationV2ToCell(
        const std::string& cellId, CellActorState& cellState, const ActorList& actorList,
        HSteamNetConnection except = k_HSteamNetConnection_Invalid);
    void sendGameSettingsToClient(HSteamNetConnection conn, const std::string& cellId);
    bool validateActorUpdate(const ConnectedClient& c, const ActorList& actorList, const char* packetName);
    bool isActorAuthorityLeaseValid(
        const ActorRegistryRecord& record, const std::string& cellId, uint64_t now = 0);
    bool shouldPreserveCombatTargetAcrossHorizon(
        const ConnectedClient& sender, const BaseActor& canonical, const BaseActor& incoming);
    void reconcileActorAuthorityTransfersForPlayer(uint32_t playerGuid);
    void prepareActorAuthorityTransferForActor(
        const std::string& cellId, ActorRegistryRecord& record, uint32_t excludedCandidateGuid = 0);
    void prepareActorAuthorityTransferAfterDisconnect(
        const std::string& cellId, ActorRegistryRecord& record);
    void cancelActorAuthorityTransfer(ActorRegistryRecord& record);
    bool isAllowedActorSender(
        const ConnectedClient& sender, const ActorRegistryRecord& record, const std::string& cellId);
    void updateActorAuthorityLeaseFromAi(const std::string& cellId, ActorRegistryRecord& record,
        const BaseActor& actor, uint64_t timestamp, const char* source);
    void broadcastActorAuthorityLease(
        const std::string& cellId, const ActorRegistryRecord& record);
    void broadcastActorAuthorityLeasesForCell(
        const std::string& cellId, CellActorState& cellState);
    bool clientEligibleForActorCell(const ConnectedClient& client, const std::string& cellId) const;
    bool clientCanSimulateActorPosition(const ConnectedClient& client, const BaseActor& actor,
        const std::string& cellId, float edgeMargin) const;
    bool clientHasActorCellLoaded(const ConnectedClient& client, const std::string& cellId) const;
    std::unordered_set<std::string> actorInterestCellsForClient(const ConnectedClient& client) const;

    enum class CrimeEnforcementState : std::uint8_t
    {
        None = 0,
        Arrest,
        ArrestPending,
        Combat,
    };

    struct CrimeHostilityState
    {
        std::uint32_t lastGuid = 0;
        std::int32_t baseFight = 0;
        std::int32_t fight = 0;
        std::int32_t crimeId = -1;
        bool liveCombat = false;
    };

    struct ActorRegistryRecord
    {
        BaseActor actor;
        uint64_t lastSnapshotTime = 0;
        // Set once by spawnActor(); never updated by client reports.
        // Used to protect freshly Lua-spawned actors from being evicted by
        // the authority's first ActorList, which can arrive before the client
        // has processed the spawn notification (timing race).
        uint64_t serverSpawnTime = 0;
        bool persistent = false;
        ActorInstanceId actorNetId = 0;
        uint32_t lastDeathEventId = 0;
        uint64_t lastPersistTime = 0;
        bool pendingPersist = false;
        std::string previousCellId;
        uint32_t previousCellAuthorityGuid = 0;
        mwmp::ActorAttackHandoff attackHandoff;
        mwmp::ActorAttackReplayGuard attackReplay;
        // Timestamp of the last accepted canonical cell migration. Position,
        // presentation, and stats snapshots must not refresh this value: the
        // reverse-handoff guard ages from a commit, not general actor traffic.
        uint64_t lastCellChangeTime = 0;
        uint32_t migrationGeneration = 0;
        uint32_t actorAuthorityGuid = 0;
        uint32_t actorAuthorityGeneration = 0;
        std::string actorAuthorityReason;
        uint32_t actorAuthorityTargetGuid = 0;
        uint64_t actorAuthorityLeaseUntilMs = 0;
        // A lease can outlive the owner's scene actor. Keep the lease until a
        // prepared replacement is Ready, but stop treating that owner as capable.
        std::optional<uint32_t> actorAuthorityUnavailableGeneration;
        // An ownerless actor may retain a combat target that has run beyond
        // every nearby simulator's loaded range. Give handoff a brief chance
        // before abandoning that unreachable chase.
        uint64_t unreachableCombatTargetSinceMs = 0;
        std::optional<ActorAuthorityTransfer> pendingAuthorityTransfer;
        uint64_t pendingAuthorityTransferStartedMs = 0;
        // Try another simulator once after a Prepare stalls, then keep the
        // pending candidate so it can become Ready when its scene actor loads.
        bool pendingAuthorityTransferFallbackAttempted = false;
        std::optional<ActorAuthorityTransfer> awaitingAuthorityTransferAck;
        uint64_t awaitingAuthorityTransferAckStartedMs = 0;
        // Server-owned durable-in-session crime enforcement identity. Network GUIDs
        // are intentionally not stored here because an offender can relog and receive
        // a new GUID while retaining the same authoritative character crime state.
        std::int64_t crimePursuitCharacterId = 0;
        uint32_t crimePursuitLastGuid = 0;
        CrimeEnforcementState crimeEnforcementState = CrimeEnforcementState::None;
        bool crimePursuitReassertArmed = false;
        uint64_t crimePursuitLastReassertMs = 0;
        // Ordinary crime hostility is offender-scoped. Native single-player Fight
        // is player-specific by construction; storing it here prevents a crime
        // against one multiplayer character from making the actor generically
        // aggressive toward whichever client currently owns actor simulation.
        std::unordered_map<std::int64_t, CrimeHostilityState> crimeHostilities;
        // Latest owner-authored temporary effects, retained independently of
        // cell rosters so disconnect handoff can preserve their remaining time.
        ESM::ActiveSpells timedSpells;
        uint64_t timedSpellsSnapshotMs = 0;
    };

    struct CellActorState
    {
        uint32_t authorityGuid = 0;
        uint32_t authorityGeneration = 0;
        uint64_t authorityStickyUntilMs = 0;
        uint32_t nextSnapshotSequence = 1;
        bool hasCompleteAuthoritySnapshot = false;
        // Exterior membership is a spatial lookup only. WorldState::actorsByNetId
        // owns actor identity and lifetime; losing this cell's publisher or
        // omitting an actor from a local roster must not delete that record.
        // Shared pointers keep legacy cell lookups compatible while migration
        // reindexes the same object instead of reconstructing it.
        std::unordered_map<std::string, std::shared_ptr<ActorRegistryRecord>> actors;
        std::unordered_set<std::string> resetSuppressedVanillaDeaths;
        std::unordered_map<std::string, uint64_t> staleLiveVanillaDeathResendMs;
    };

    struct LuaActorLocation
    {
        std::string cellId;
        std::string actorKey;
    };

    // ── State ─────────────────────────────────────────────────────────────
    ActorRegistryRecord* findTrackedActor(CellActorState& cellState,
        const BaseActor& actor,
        ConnectedClient& sender,
        const char* packetName);
    ActorRegistryRecord* findActorByNetId(ActorInstanceId actorNetId, std::string* cellId = nullptr);
    std::shared_ptr<ActorRegistryRecord> removeActorFromOtherCells(
        const BaseActor& actor,
        const std::string& destinationCellId,
        std::unordered_set<std::string>& changedCellIds);
    void broadcastActorListForCell(const std::string& cellId, CellActorState& cellState);
    ActorInstanceId ensureActorNetId(ActorRegistryRecord& record, const std::string& cellId);
    void forgetActorNetId(ActorInstanceId actorNetId);
    ActorIdentityList buildActorIdentityList(
        const std::string& cellId,
        CellActorState& cellState,
        std::unordered_map<std::string, ActorRegistryRecord>& actors);
    void broadcastActorIdentityRemovalForCell(
        const std::string& cellId,
        CellActorState& cellState,
        const std::vector<ActorRegistryRecord>& records,
        ActorRemovalReason removalReason = ActorRemovalReason::Generic);
    void upsertSpawnedActorDynamicRecordLinkIfNeeded(const BaseActor& actor);
    void rememberActorLocation(const BaseActor& actor, const std::string& cellId);
    void forgetActorLocation(const BaseActor& actor, const std::string& cellId = {});
    void rememberDeadVanillaActor(const ActorRegistryRecord& record);
    void forgetDeadVanillaActor(const BaseActor& actor, const std::string& cellId = {});
    const ActorRegistryRecord* findDeadVanillaActor(
        const BaseActor& actor, std::string* cellId = nullptr) const;
    void rememberDisposedVanillaActor(const BaseActor& actor);
    const BaseActor* findDisposedVanillaActor(const BaseActor& actor) const;
    bool disposeCorpseAuthoritative(
        const ActorRegistryRecord& record,
        const std::string& canonicalCellId,
        uint32_t requestingGuid);
    bool rejectStaleAliveVanillaActor(
        const BaseActor& actor,
        const std::string& incomingCellId,
        const ConnectedClient& sender,
        const char* packetName) const;
    bool rejectResetStaleDeadVanillaActor(
        const BaseActor& actor,
        const std::string& incomingCellId,
        const ConnectedClient& sender,
        const char* packetName) const;
    void clearResetStaleDeathSuppressionForAliveVanillaActor(
        const BaseActor& actor,
        const std::string& incomingCellId);
    std::size_t mergeDeadVanillaActorsForCell(
        const std::string& cellId,
        std::unordered_map<std::string, ActorRegistryRecord>& actors) const;

    ISteamNetworkingSockets* mInterface    = nullptr;
    HSteamListenSocket       mListenSocket = k_HSteamListenSocket_Invalid;
    HSteamNetPollGroup       mPollGroup    = k_HSteamNetPollGroup_Invalid;

    struct ActiveVehicleRecord
    {
        PlacedObject parkedObject;
        std::string profileId;
    };

    std::unordered_map<HSteamNetConnection, ConnectedClient> mClients;
    std::unordered_map<uint32_t, ActiveVehicleRecord> mActiveVehiclesByDriver;
    uint32_t    mNextGuid  = 1;
    uint64_t    mNextActorAuthorityTransferId = 1;
    uint64_t    mNextActorAuthorityTransferSweepMs = 0;
    uint16_t    mPort;
    std::atomic<bool> mRunning { false };
    std::chrono::steady_clock::time_point mStartTime;
    struct ServerLoopDiagnostics
    {
        std::chrono::steady_clock::time_point windowStart;
        std::size_t loops = 0;
        std::size_t messages = 0;
        std::size_t maxMessagesPerPoll = 0;
        std::size_t pollsAtReceiveLimit = 0;
        std::size_t slowHandlers = 0;
        std::size_t playerPositionRelays = 0;
        double loopTotalMs = 0.0;
        double loopMaxMs = 0.0;
        double playerPositionRelayTotalMs = 0.0;
        double playerPositionRelayMaxMs = 0.0;
    } mLoopDiagnostics;
    bool mGeneratedRecordGcScheduled = false;
    std::chrono::steady_clock::time_point mGeneratedRecordGcDueTime {};
    std::string mGeneratedRecordGcReason;
    bool mAdminHttpEnabled = true;
    int mAdminHttpPort = 8081;
    int mAdminHttpTimeoutMs = 250;
    int mAdminResetTimeoutMs = 30000;
    std::string mAdminHttpHost = "127.0.0.1";
    std::unique_ptr<AdminHttpServer> mAdminHttpServer;
    AdminMutationQueue mAdminMutationQueue;
    std::mutex mPendingAdminDiagnosticMutex;
    std::vector<std::pair<std::uint32_t, std::string>> mPendingAdminDiagnosticCommands;
    MechanicsSnapshotRegistry mMechanicsSnapshots;
    std::unordered_map<std::uint32_t, std::uint32_t> mCombatResultSequencesByAuthority;
    struct PendingCombatPresentation
    {
        Attack attack;
        std::uint64_t createdAtMs = 0;
    };
    // Ephemeral proposal-side presentation metadata. Gameplay/crime durability
    // remains in combat_events; these fields only survive long enough to replay
    // a server-accepted hit to observers with the attacker's original geometry.
    std::unordered_map<std::uint64_t, PendingCombatPresentation> mPendingCombatPresentations;

    // ── World state ───────────────────────────────────────────────────────
    // Server is the authoritative clock. Day/month/year are tracked so new
    // joiners receive a complete Time packet. The calendar uses simplified
    // 30-day months; full Morrowind calendar accuracy is a later concern.
    struct WorldState
    {
        struct StoredDynamicRecord
        {
            std::string recordType;
            std::string recordId;
            std::string data;
            std::string recordScope = "permanent";
            bool persistent = true;
            uint64_t sequence = 0;
            std::vector<std::string> dependencyRecordIds;
        };

        float gameHour   = 8.f;   // 0..24
        int   day        = 1;
        int   month      = 0;     // 0-based (0=Morning Star)
        int   year       = 427;
        float timeScale  = 30.f;  // game-seconds per real-second
        int   weather    = 0;

        // Periodic time-broadcast timer (seconds of real time)
        float timeSyncTimer = 0.f;
        static constexpr float TIME_SYNC_RATE = 60.f;

        // Authoritative door states: cellId → list of door entries.
        std::map<std::string, std::vector<mwmp::DoorEntry>> doorStates;
        std::map<std::string, std::vector<mwmp::PlacedObject>> placedObjects;
        std::map<std::string, std::vector<mwmp::PlacedObjectIdentity>> takenItemReferences;
        std::unordered_map<std::string, mwmp::WorldItemMutation> worldItemCountOverrides;
        std::unordered_map<std::string, mwmp::ContainerRecord> containers;
        std::unordered_map<std::string, StoredDynamicRecord> dynamicRecords;
        std::unordered_map<std::string, CellActorState> actorCells;
        // Primary actor-ID lookup. Exterior cell changes move the spatial
        // index entry without replacing the shared AI, combat, or lease record.
        std::unordered_map<ActorInstanceId, std::shared_ptr<ActorRegistryRecord>> actorsByNetId;
        std::unordered_map<std::string, std::string> actorLocations;
        // An ActorList can omit and later recreate a vanilla actor. Keep its
        // highest lease generation so a new record cannot send an older lease.
        std::unordered_map<ActorInstanceId, uint32_t> actorAuthorityGenerationHighWater;
        // A recreated record must also retain its latest cell-migration epoch.
        // Otherwise Prepare can advertise generation 1 to a client that already
        // crossed the actor into a later generation and will never send Ready.
        std::unordered_map<ActorInstanceId, uint32_t> actorMigrationGenerationHighWater;
        std::unordered_map<std::string, std::unordered_map<std::string, ActorRegistryRecord>> deadVanillaActorCells;
        std::unordered_map<std::string, BaseActor> disposedVanillaActors;
        uint64_t nextObjectMpNum = 1;
        uint64_t nextActorMpNum = 1;
        uint64_t nextDynamicRecordSequence = 1;

        // Weather — reported by the host (guid 1) and relayed to others.
        bool        hasWeather        = false;
        uint32_t    hostGuid          = 0;
        int         weatherCurrent    = 0;
        int         weatherNext       = -1;
        float       weatherTransition = 0.f;
        std::string weatherRegion;
    } mWorld;

    // ── Scripting ─────────────────────────────────────────────────────────
    LuaServerContext mLua { this };
    std::unordered_map<ActorInstanceId, LuaActorLocation> mLuaDirtyActors;
    std::unordered_set<ActorInstanceId> mLuaRemovedActors;

    // ── Master server ──────────────────────────────────────────────────────
    // Populated from server.cfg / command-line before run() is called.
    MasterServerClient mMasterClient;
    std::string        mServerName   = "OpenMW Multiplayer Server";
    std::string        mServerPasswordHash;
    std::string        mMasterUrl;   ///< empty → do not register
    std::string        mLauncherProfile;
    std::string        mGameMode     = "Co-op";
    std::string        mLanAddress;
    bool               mPasswordProtected = false;

    std::optional<PlayerDatabase> mPlayerDb;
    ServerContentRegistry::Config mContentRegistryConfig;
    std::unique_ptr<ServerContentRegistry> mContentRegistry;
    std::unique_ptr<ServerCollisionWorld> mCollisionWorld;
    std::unique_ptr<ServerAwarenessRollSource> mObservationRollSource;
    std::unique_ptr<ObservationService> mObservationService;
    CollisionCellOwnership mCollisionOwnership;
    float mObservationAlarmRadius = 2000.f;
    float mDoorInteractionRadius = 512.f;
    bool mObservationDiagnosticsEnabled = false;
    std::filesystem::path mServerLuaPackageRoot;
    std::unique_ptr<ServerLuaPackageRegistry> mServerLuaPackageRegistry;
    std::unordered_map<HSteamNetConnection, ServerLuaPackageSendQueue> mPackageSendQueues;
    std::string                   mDbPath            = "playerdata.db";
    std::string                   mDefaultSpawnCell  = "toddtest";
    Position                      mDefaultSpawnPosition;
    bool                          mHasDefaultSpawnPosition = false;
    std::vector<PlayerMark>       mDefaultPlayerMarks;
    std::string                   mGeneratedRecordIdPrefix = "$custom";
    int                           mMaxPlayersConfig   = 32;
    int                           mMaxCharsPerAccount = 5; ///< 0 = unlimited; overridden from config.lua
    int                           mActorAuthorityExteriorRadius = 1;
    int                           mActorAuthorityStickyMs = 3000;
    bool                          mActorAuthorityPreferExactCell = true;
    bool                          mAnnouncePlayerDeaths = true;
    bool                          mGuardArrestDialogueEnabled = false;
    bool                          mModChecksEnabled = false;
    bool                          mModChecksStrictOrder = false;
    bool                          mModChecksRequireExactList = false;
    std::string                   mModChecksHelpUrl;
    std::vector<ContentFileRule>  mRequiredContentFiles;
    std::vector<ContentFileRule>  mRequiredLuaScripts;
    std::string                   mResolvedContentFingerprint;
    std::unordered_map<std::string, std::unordered_set<records::RecordType>> mRuntimeRecordCapabilities;
    std::unordered_set<std::string> mRuntimeRecordContentIds;
    std::unordered_set<std::string> mRuntimeRecordAssets;
    std::size_t                   mRuntimeRecordRequestsPerMinute = 30;
    std::size_t                   mRuntimeRecordMaxPerCharacter = 2048;
    /// Server-side mirror of the client "projectiles enchant multiplier"
    /// setting; 0 = one projectile enchanted at a time (native default).
    float                         mEnchantProjectilesMultiplier = 0.f;
    enum class JournalSharingMode { Player, Group, Server };
    JournalSharingMode             mJournalSharingMode = JournalSharingMode::Player;
    std::vector<JournalSharingGroup> mJournalSharingGroups;

    // ── Config ────────────────────────────────────────────────────────────
    static constexpr float       MAX_MOVE_SPEED = 600.f;
    void loadPersistentWorldState();
    bool repairContainerRestockingMetadata(ContainerRecord& record, int playerLevel);
    bool ensureContainerItemIdentities(ContainerRecord& record);
    bool isCurrentStaticContainerAuthorityGeneration(const InventorySourceIdentity& identity) const;
    std::uint32_t currentActorAuthorityGenerationForCell(std::string_view cellId) const;
    void sendCellStateToClient(HSteamNetConnection conn, const std::string& cellId);
    void sendCellObjectStateToClient(HSteamNetConnection conn, const std::string& cellId);
    void sendDoorStateToClient(HSteamNetConnection conn, const std::string& cellId);
};

} // namespace mwmp

#endif // OPENMW_SERVER_SERVER_HPP
