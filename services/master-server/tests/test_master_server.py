from __future__ import annotations

import ipaddress
import hashlib
import json
import logging
import time
from dataclasses import replace

import pytest
from fastapi.testclient import TestClient

from master_server import Registry, Settings, create_app, PROFILE_LIMIT, REGISTRATION_LIMIT


def profile_text(**changes):
    profile = {"id": "community", "name": "Community", "version": "1", "packages": [],
               "content": ["Morrowind.esm"]}
    profile.update(changes)
    return json.dumps(profile, ensure_ascii=False)


def test_profile_discovery_digest_lifecycle_and_no_token_leak(api):
    client, clock = api
    text = profile_text(name="Community Ω", host="malicious.example", port=1)
    registered = register(client, launcher_profile=text)
    listing = client.get("/v1/servers").json()[0]
    assert listing["mod_profile_sha256"] == hashlib.sha256(text.encode()).hexdigest()
    assert listing["host"] == "198.51.100.10" and listing["port"] == 25565
    assert "launcher_profile" not in listing and "token" not in listing
    url = f'/v1/servers/{registered["id"]}/profile'
    response = client.get(url)
    assert response.text == text
    assert response.headers["content-type"].startswith("application/json")
    assert response.headers["x-content-type-options"] == "nosniff"
    assert response.headers["cache-control"] == "no-store"
    assert registered["token"] not in response.text
    clock.advance(11)
    assert client.get(url).status_code == 404


@pytest.mark.parametrize("text", [
    "[]", '{"id":"x","id":"y"}', '{"id":NaN}',
    profile_text(umo={"url": "https://evil.example/list.json"}),
    profile_text(command="powershell"), profile_text(mode="installed"),
    profile_text(packages=[{}] * 129), profile_text(description="x" * PROFILE_LIMIT),
    profile_text(description="Ω" * (PROFILE_LIMIT // 2 + 1)),
    profile_text(packages=[[[[[[]]]]]] * 129),
    '{"id":"x","name":"x","version":"1","packages":' + '[' * 100 + '0' + ']' * 100 + '}',
], ids=["array", "duplicate", "nonfinite", "external-list", "command", "installed", "package-count", "size", "utf8-size", "nested-count", "depth"])
def test_untrusted_profiles_rejected(api, text):
    client, _ = api
    assert client.post("/v1/servers/register", content=json.dumps(registration(launcher_profile=text), ensure_ascii=False).encode(), headers={"Content-Type": "application/json"}).status_code == 422
    assert client.get("/v1/servers").json() == []


def test_profile_replacement_unregister_and_body_limit(api):
    client, _ = api
    old = register(client, launcher_profile=profile_text())
    new = register(client, launcher_profile=profile_text(version="2"))
    assert client.get(f'/v1/servers/{old["id"]}/profile').status_code == 404
    assert client.get(f'/v1/servers/{new["id"]}/profile').json()["version"] == "2"
    client.post("/v1/servers/unregister", json={"token": new["token"]})
    assert client.get(f'/v1/servers/{new["id"]}/profile').status_code == 404
    assert client.post("/v1/servers/register", content=b" " * (REGISTRATION_LIMIT + 1)).status_code == 413


def test_password_protected_listing_and_hosted_profile(api):
    client, _ = api
    text = profile_text(encoding="win1251", fallbacks=["Fonts_Font_0,magic_cards_regular"])
    protected = register(client, port=25566, password_protected=True, launcher_profile=text)
    register(client)
    listed = {entry["port"]: entry for entry in client.get("/v1/servers").json()}
    assert listed[25566]["password_protected"] is True
    assert listed[25565]["password_protected"] is False
    assert "password" not in listed[25566]
    assert client.get(f'/v1/servers/{protected["id"]}/profile').text == text


def test_large_profile_round_trip_remains_bounded(api):
    client, _ = api
    text = profile_text(packages=[{"actions": [{"data": "A" * (1024 * 1024)}]}])
    registered = register(client, launcher_profile=text)
    response = client.get(f'/v1/servers/{registered["id"]}/profile')
    assert response.status_code == 200 and response.text == text
    listed = client.get('/v1/servers').json()[0]
    assert listed["mod_profile_sha256"] == hashlib.sha256(text.encode()).hexdigest()


def test_registry_per_address_capacity(api):
    client, _ = api
    for i in range(16):
        register(client, port=26000 + i)
    assert client.post("/v1/servers/register", json=registration(port=26017)).status_code == 429


class FakeClock:
    def __init__(self) -> None:
        self.value = 1000.0

    def __call__(self) -> float:
        return self.value

    def advance(self, seconds: float) -> None:
        self.value += seconds


def settings(*, trusted_proxy_networks=()) -> Settings:
    return Settings(
        heartbeat_timeout=10,
        max_players=64,
        endpoint_rate_seconds=0,
        ip_rate_window_seconds=60,
        ip_rate_max=20,
        list_cache_seconds=0,
        supported_protocols=frozenset({1, 2}),
        trusted_proxy_networks=trusted_proxy_networks,
        geoip_db_path=None,
    )


@pytest.fixture
def api():
    clock = FakeClock()
    config = settings()
    registry = Registry(config, clock=clock, country_lookup=lambda _: "US")
    app = create_app(config, registry=registry)
    with TestClient(app, client=("198.51.100.10", 50000)) as client:
        yield client, clock


def registration(**overrides):
    body = {
        "name": 'A "quoted" {server} \\ Ω',
        "port": 25565,
        "max_players": 32,
        "build_version": "0.51.0-dev",
        "protocol_version": 1,
        "game_mode": "Co-op",
    }
    body.update(overrides)
    return body


def register(client: TestClient, **overrides) -> dict:
    response = client.post("/v1/servers/register", json=registration(**overrides))
    assert response.status_code == 201, response.text
    return response.json()


def test_register_list_heartbeat_and_unregister(api):
    client, _ = api
    registered = register(client)

    listed = client.get("/v1/servers")
    assert listed.status_code == 200
    assert listed.json() == [
        {
            "id": registered["id"],
            "name": 'A "quoted" {server} \\ Ω',
            "host": "198.51.100.10",
            "port": 25565,
            "current_players": 0,
            "max_players": 32,
            "build_version": "0.51.0-dev",
            "protocol_version": 1,
            "game_mode": "Co-op",
            "country": "US",
            "password_protected": False,
        }
    ]

    heartbeat = client.post(
        "/v1/servers/heartbeat",
        json={"token": registered["token"], "current_players": 7},
    )
    assert heartbeat.status_code == 200
    assert client.get("/v1/servers").json()[0]["current_players"] == 7

    removed = client.post(
        "/v1/servers/unregister", json={"token": registered["token"]}
    )
    assert removed.status_code == 200
    assert client.get("/v1/servers").json() == []


def test_heartbeat_rejects_player_count_above_registered_max(api):
    client, _ = api
    registered = register(client, max_players=2)
    response = client.post(
        "/v1/servers/heartbeat",
        json={"token": registered["token"], "current_players": 3},
    )
    assert response.status_code == 422


def test_listing_expires_after_heartbeat_timeout(api):
    client, clock = api
    register(client)
    clock.advance(11)
    assert client.get("/v1/servers").json() == []


def test_duplicate_endpoint_replaces_previous_registration(api):
    client, _ = api
    first = register(client, name="First")
    second = register(client, name="Second")
    listed = client.get("/v1/servers").json()
    assert [entry["name"] for entry in listed] == ["Second"]

    stale_heartbeat = client.post(
        "/v1/servers/heartbeat",
        json={"token": first["token"], "current_players": 1},
    )
    assert stale_heartbeat.status_code == 404
    assert first["id"] != second["id"]


def test_multiple_endpoints_behind_one_address_can_register(api):
    client, _ = api
    register(client, name="First", port=25565)
    register(client, name="Second", port=25566)
    assert len(client.get("/v1/servers").json()) == 2


def test_lan_address_is_used_only_for_same_public_ip():
    config = settings()
    registry = Registry(config, country_lookup=lambda _: "US")
    app = create_app(config, registry=registry)
    with TestClient(app, client=("198.51.100.10", 50000)) as local_client:
        register(local_client, lan_address="192.168.1.236")
        response = local_client.get("/v1/servers")
        assert response.json()[0]["host"] == "192.168.1.236"
        assert response.headers["Cache-Control"].startswith("private")

    with TestClient(app, client=("203.0.113.20", 50000)) as remote_client:
        assert remote_client.get("/v1/servers").json()[0]["host"] == "198.51.100.10"


def test_broader_source_address_rate_limit():
    config = replace(settings(), ip_rate_max=2)
    app = create_app(config, registry=Registry(config, country_lookup=lambda _: "US"))
    with TestClient(app, client=("198.51.100.10", 50000)) as client:
        assert client.post(
            "/v1/servers/register", json=registration(port=25565)
        ).status_code == 201
        assert client.post(
            "/v1/servers/register", json=registration(port=25566)
        ).status_code == 201
        assert client.post(
            "/v1/servers/register", json=registration(port=25567)
        ).status_code == 429


@pytest.mark.parametrize(
    "overrides",
    [
        {"name": "   "},
        {"game_mode": "\t"},
        {"build_version": ""},
        {"port": 0},
        {"port": 65536},
        {"max_players": 65},
        {"protocol_version": 0},
        {"protocol_version": 99},
        {"lan_address": "8.8.8.8"},
    ],
)
def test_rejects_malformed_or_empty_metadata(api, overrides):
    client, _ = api
    response = client.post("/v1/servers/register", json=registration(**overrides))
    assert response.status_code == 422


def test_filters_by_protocol_version(api):
    client, _ = api
    register(client, name="Protocol one", port=25565, protocol_version=1)
    register(client, name="Protocol two", port=25566, protocol_version=2)
    listed = client.get("/v1/servers", params={"protocol_version": 2}).json()
    assert [entry["name"] for entry in listed] == ["Protocol two"]


def test_public_responses_never_expose_tokens_or_timestamps(api):
    client, _ = api
    registered = register(client)
    serialized = client.get("/v1/servers").text
    assert registered["token"] not in serialized
    assert "token" not in serialized
    assert "heartbeat" not in serialized
    assert "timestamp" not in serialized


def test_spoofed_forwarded_header_is_ignored_by_default(api):
    client, _ = api
    client.post(
        "/v1/servers/register",
        json=registration(),
        headers={"X-Forwarded-For": "203.0.113.77"},
    )
    assert client.get("/v1/servers").json()[0]["host"] == "198.51.100.10"


def test_forwarded_header_is_honored_for_configured_proxy():
    config = settings(
        trusted_proxy_networks=(ipaddress.ip_network("198.51.100.0/24"),)
    )
    registry = Registry(config, country_lookup=lambda _: "US")
    app = create_app(config, registry=registry)
    with TestClient(app, client=("198.51.100.10", 50000)) as client:
        response = client.post(
            "/v1/servers/register",
            json=registration(),
            headers={"X-Forwarded-For": "203.0.113.77"},
        )
        assert response.status_code == 201
        assert client.get("/v1/servers").json()[0]["host"] == "203.0.113.77"


def test_health_prunes_expired_servers(api):
    client, clock = api
    register(client)
    assert client.get("/health").json() == {
        "status": "ok",
        "active_servers": 1,
    }
    clock.advance(11)
    assert client.get("/health").json() == {
        "status": "ok",
        "active_servers": 0,
    }


def test_tls_diagnostic_is_validated_and_logged_without_user_content(api, caplog):
    client, _ = api
    body = {
        "schema_version": 1,
        "request_id": "00112233445566778899aabbccddeeff",
        "build_commit": "f6d6e096aa",
        "master_host": "master.fetchers.org",
        "resolved_addresses": "163.192.106.225",
        "error": "SSLServerVerification",
        "ssl_error": 1,
        "ssl_backend_error": "20",
        "client_time_unix": int(time.time()) - 30,
        "elapsed_ms": 321,
    }
    with caplog.at_level(logging.WARNING, logger="openmw_master.tls_diagnostics"):
        response = client.post(
            "/v1/client-diagnostics/tls",
            json=body,
            headers={"User-Agent": "Fetcher-Simulator/f6d6e096aa", "X-Request-ID": "nginx-id"},
        )

    assert response.status_code == 202
    event = json.loads(caplog.records[-1].message)
    assert event["event"] == "client_tls_diagnostic"
    assert event["source_ip"] == "198.51.100.10"
    assert event["request_id"] == body["request_id"]
    assert event["ssl_backend_error"] == "20"
    assert event["resolved_addresses"] == "163.192.106.225"
    assert 25 <= event["clock_delta_seconds"] <= 35
    assert "body" not in event


@pytest.mark.parametrize(
    "overrides",
    [
        {"request_id": "not-hex"},
        {"build_commit": "not a commit"},
        {"master_host": "https://master.fetchers.org/path?secret=1"},
        {"resolved_addresses": "163.192.106.225; rm -rf /"},
        {"error": "MadeUpTlsError"},
        {"ssl_backend_error": "-1"},
        {"elapsed_ms": 60001},
        {"unexpected": "content"},
    ],
)
def test_tls_diagnostic_rejects_unbounded_or_unexpected_metadata(api, overrides):
    client, _ = api
    body = {
        "schema_version": 1,
        "request_id": "00112233445566778899aabbccddeeff",
        "build_commit": "f6d6e096aa",
        "master_host": "master.fetchers.org",
        "resolved_addresses": "163.192.106.225",
        "error": "SSLConnection",
        "ssl_error": 0,
        "ssl_backend_error": "0",
        "client_time_unix": 1787716800,
        "elapsed_ms": 250,
    }
    body.update(overrides)
    assert client.post("/v1/client-diagnostics/tls", json=body).status_code == 422


def test_unknown_and_malformed_tokens(api):
    client, _ = api
    malformed = client.post(
        "/v1/servers/heartbeat",
        json={"token": "not-a-token", "current_players": 0},
    )
    assert malformed.status_code == 422

    unknown = client.post(
        "/v1/servers/heartbeat",
        json={
            "token": "00000000-0000-4000-8000-000000000000",
            "current_players": 0,
        },
    )
    assert unknown.status_code == 404
