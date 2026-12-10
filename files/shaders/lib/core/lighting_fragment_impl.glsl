#if @useGPUShader4
    #extension GL_EXT_gpu_shader4: require
#endif

#if @lightingMethodClustered
    #include "lib/light/bindings.glsl"
#else
    #include "lib/light/bindings-legacy.glsl"
#endif

#include "lib/light/util.glsl"

uniform float near;
uniform vec2 screenRes;
uniform vec3 gridSize;

#if @lightingMethodClustered
#if @pointLightShadows
layout(binding = @pointShadowTextureUnit) uniform sampler2DArrayShadow omw_PointShadowDepth[2];
#if @highResolutionFocusedShadows
layout(binding = @focusedPointShadowTextureUnit) uniform sampler2DArrayShadow omw_FocusedPointShadowDepth;
#endif
uniform mat4 omw_PointShadowViewToWorld;
uniform vec2 omw_PointShadowBias;
uniform vec2 omw_PlayerPointShadow; // Clustered light index and strength of the player-only map.
uniform mat4 omw_PlayerPointShadowProjection;
uniform mat4 omw_FocusedPointShadowProjection[@focusedPointShadowSlots];
uniform bool omw_IsLocalPlayer;

float focusedPointShadow(vec3 receiver, mat4 projection, int slot)
{
    vec4 clip = projection * vec4(receiver, 1.0);
    if (clip.w <= 0.0 || any(greaterThanEqual(abs(clip.xyz), vec3(clip.w))))
        return 1.0;
    vec3 projected = clip.xyz * (0.5 / clip.w) + 0.5;
#if @highResolutionFocusedShadows
    if (slot > 0)
        return texture(omw_FocusedPointShadowDepth, vec4(projected.xy, float(slot - 1), projected.z));
#endif
    return texture(omw_PointShadowDepth[1], vec4(projected.xy, float(6 * slot), projected.z));
}
#endif

float pointShadowVisibility(uint lightIndex, PointLight light, vec3 lightToSurface, vec3 viewNormal)
{
#if @pointLightShadows
    float playerShadow = !omw_IsLocalPlayer && float(lightIndex) == omw_PlayerPointShadow.x
        ? omw_PlayerPointShadow.y : 0.0;
    if (max(max(light.shadows.z, light.shadows.w), playerShadow) <= 0.0
        || dot(lightToSurface, lightToSurface) >= light.radius * light.radius
        || dot(viewNormal, lightToSurface) >= 0.0)
        return 1.0;

    float visibility = 1.0;
    bool focusedMoving = light.shadows.w > 0.0 && light.shadows.y < 0.0;
    if (playerShadow > 0.0 || focusedMoving)
    {
        vec3 receiver = light.position.xyz + lightToSurface + viewNormal * omw_PointShadowBias.y;
        receiver -= normalize(lightToSurface) * omw_PointShadowBias.x;
        if (playerShadow > 0.0)
            visibility = mix(1.0, focusedPointShadow(receiver, omw_PlayerPointShadowProjection, 0), playerShadow);
        if (focusedMoving && visibility > 0.0)
        {
            int slot = int(-light.shadows.y);
            float moving = focusedPointShadow(receiver, omw_FocusedPointShadowProjection[slot - 1], slot);
            visibility = min(visibility, mix(1.0, moving, light.shadows.w));
        }
    }
    if ((light.shadows.z <= 0.0 && (light.shadows.w <= 0.0 || focusedMoving)) || visibility <= 0.0)
        return visibility;

    vec3 direction = mat3(omw_PointShadowViewToWorld) * (lightToSurface + viewNormal * omw_PointShadowBias.y);
    vec3 axis = abs(direction);
    float depth = max(max(axis.x, axis.y), axis.z);
    float distance = depth - omw_PointShadowBias.x;
    float nearPlane = max(0.5, light.radius / 2048.0);
    if (distance <= nearPlane || distance >= light.radius)
        return visibility;

    // Match the six light cameras (+X, -X, +Y, -Y, +Z, -Z).
    float face;
    vec2 coords;
    if (axis.x >= axis.y && axis.x >= axis.z)
    {
        face = direction.x >= 0.0 ? 0.0 : 1.0;
        coords = vec2(direction.x >= 0.0 ? -direction.z : direction.z, -direction.y);
    }
    else if (axis.y >= axis.z)
    {
        face = direction.y >= 0.0 ? 2.0 : 3.0;
        coords = vec2(direction.x, direction.y >= 0.0 ? direction.z : -direction.z);
    }
    else
    {
        face = direction.z >= 0.0 ? 4.0 : 5.0;
        coords = vec2(direction.z >= 0.0 ? direction.x : -direction.x, -direction.y);
    }

    vec2 uv = coords * (0.5 / depth) + 0.5;
    float reference = light.radius * (distance - nearPlane) / (distance * (light.radius - nearPlane));
    if (light.shadows.z > 0.0)
    {
        float layer = 6.0 * light.shadows.x + face;
        float fixedShadow = texture(omw_PointShadowDepth[0], vec4(uv, layer, reference));
        visibility = min(visibility, mix(1.0, fixedShadow, light.shadows.z));
    }
    if (light.shadows.w > 0.0 && !focusedMoving && visibility > 0.0)
    {
        float layer = 6.0 * light.shadows.y + face;
        float moving = texture(omw_PointShadowDepth[1], vec4(uv, layer, reference));
        visibility = min(visibility, mix(1.0, moving, light.shadows.w));
    }
    return visibility;
#else
    return 1.0;
#endif
}
#endif

void doLighting(vec2 screenCoord, vec3 viewPos, vec3 viewNormal, float shininess, float shadowing, out vec3 diffuseLight, out vec3 ambientLight, out vec3 specularLight) {
    vec3 viewDir = normalize(viewPos);
    shininess = max(shininess, 1e-4);

    diffuseLight = vec3(0.0);
    ambientLight = vec3(0.0);
    specularLight = vec3(0.0);

    calcDirectionalLighting(sun, viewDir, viewNormal, shininess, diffuseLight, ambientLight, specularLight);

    diffuseLight *= shadowing;
    specularLight *= shadowing;

#if @lightingMethodClustered
    LightGrid grid = lightGrid[getClusterTileIndex(screenRes, gridSize, near, screenCoord, viewPos.z)];
    for (uint i = 0u; i < grid.count; ++i) {
        uint lightIndex = lightIndexList[grid.offset + i];
        PointLight light = pointLight[lightIndex];
        float visibility = pointShadowVisibility(lightIndex, light, viewPos - light.position.xyz, viewNormal);
#else
    for (int i = 0; i < PointLightCount; ++i) {
        PointLight light = PointLight(
            vec4(lcalcPosition(i), 1.0),
            vec4(lcalcDiffuse(i), 0.0),
            vec4(lcalcAmbient(i), 0.0),
            lcalcSpecular(i),
            lcalcConstantAttenuation(i),
            lcalcLinearAttenuation(i),
            lcalcQuadraticAttenuation(i),
            lcalcRadius(i),
            vec4(0.0),
            vec4(0.0),
            vec4(0.0)
        );
        float visibility = 1.0;
#endif

        calcPointLighting(light, viewDir, viewPos, viewNormal, shininess, visibility, diffuseLight, ambientLight, specularLight);
    }
}

#if @lightingMethodClustered
vec3 doSpecularLighting(vec2 screenCoord, vec3 viewPos, vec3 viewNormal) {
    vec3 specular = vec3(0.0);
    vec3 viewDir = normalize(viewPos);
    float shininess = 50.0;

    LightGrid grid = lightGrid[getClusterTileIndex(screenRes, gridSize, near, screenCoord, viewPos.z)];
    for (uint i = 0u; i < grid.count; ++i) {
        uint lightIndex = lightIndexList[grid.offset + i];
        PointLight light = pointLight[lightIndex];

        vec3 lightPos = vectorToEmitter(light, viewPos);
        float lightDistance = max(length(lightPos), 1e-4);
        vec3 lightDir = lightPos / lightDistance;
        float attenuation = calcAttenuation(light, lightDistance) * clusterFade(viewPos, light.radius)
            * emitterFacing(light, lightDir);
        attenuation *= pointShadowVisibility(lightIndex, light, viewPos - light.position.xyz, viewNormal);
        specular += light.specular.xyz * specularIntensity(viewNormal, viewDir, shininess, lightDir) * attenuation;
    }

    return specular;
}
#else
vec3 doSpecularLighting(vec2 screenCoord, vec3 viewPos, vec3 viewNormal) { return vec3(0.0); }
#endif
