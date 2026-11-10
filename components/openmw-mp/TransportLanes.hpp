#ifndef OPENMW_MP_TRANSPORTLANES_HPP
#define OPENMW_MP_TRANSPORTLANES_HPP

#include <cstddef>
#include <cstdint>

namespace mwmp::TransportLanes
{
    enum Role : std::uint16_t
    {
        System,
        ActorRealtime,
        ActorBootstrap,
    };

    inline constexpr int Priorities[6]{};
    inline constexpr std::uint16_t Weights[6]{ 4, 4, 2, 4, 4, 2 };

    constexpr std::uint16_t lane(Role role, bool reliable, std::size_t size)
    {
        // GNS upgrades unreliable payloads above its 15 * 1100 byte limit to reliable.
        constexpr std::size_t maxUnreliableSize = 15 * 1100;
        // Keep snapshot traffic out of the reliable message number sequence. A gap
        // of a million messages on a mixed lane can close a healthy connection.
        return reliable || size > maxUnreliableSize ? role : role + 3;
    }
}

#endif
