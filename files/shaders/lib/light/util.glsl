#ifndef LIB_LIGHT_UTIL
#define LIB_LIGHT_UTIL

#include "lib/light/struct.glsl"

uniform float clusterFar;
uniform bool pointLightDistanceLimited;

float fade(float x)
{
    x = clamp(x, 0.0, 1.0);
    x = 1.0 - x * x;
    x = 1.0 - x * x;
    return x;
}

float lambert(vec3 viewNormal, vec3 lightDir, vec3 viewDir)
{
    float lambert = dot(viewNormal, lightDir);
#ifndef GROUNDCOVER
    lambert = max(lambert, 0.0);
#else
    float eyeCosine = dot(viewNormal, viewDir);
    if (lambert < 0.0)
    {
        lambert = -lambert;
        eyeCosine = -eyeCosine;
    }
    lambert *= clamp(-8.0 * (1.0 - 0.3) * eyeCosine + 1.0, 0.3, 1.0);
#endif
    return lambert;
}

float specularIntensity(vec3 viewNormal, vec3 viewDir, float shininess, vec3 lightDir)
{
    if (dot(viewNormal, lightDir) > 0.0)
    {
        vec3 halfVec = normalize(lightDir - viewDir);
        float NdotH = max(dot(viewNormal, halfVec), 0.0);
        return pow(NdotH, shininess);
    }

    return 0.0;
}

float calcAttenuation(PointLight light, float dist) {
    float attenuation = 1.0 / (light.constant + light.linear * dist + light.quadratic * dist * dist);
    #if !@classicFalloff || @lightingMethodClustered
        // Fade illumination out to 0 when reaching the lights radius
        attenuation *= 1.0 - fade((dist / light.radius - 0.75) / 0.25);
    #endif
    return attenuation;
}

int getClusterTileIndex(vec2 screenRes, vec3 gridSize, float near, vec2 screenCoord, float viewSpaceZ) {
    float depth = clamp(abs(viewSpaceZ), near, clusterFar);
    int zTile = int(log(depth / near) * gridSize.z / log(clusterFar / near));
    vec2 tileSize = screenRes / vec2(gridSize.xy);
    ivec3 tile = clamp(ivec3(screenCoord / tileSize, zTile), ivec3(0), ivec3(gridSize) - 1);
    int tileIndex = tile.x + (tile.y * int(gridSize.x)) + (tile.z * int(gridSize.x) * int(gridSize.y));

    return tileIndex;
}

void calcDirectionalLighting(DirectionalLight light, vec3 viewDir, vec3 viewNormal, float shininess, inout vec3 diffuseLight, inout vec3 ambientLight, inout vec3 specularLight) {
    vec3 dir = normalize(light.position.xyz);
    ambientLight += light.ambient.xyz;
    diffuseLight += light.diffuse.xyz * lambert(viewNormal, dir, viewDir);
    specularLight += light.specular.xyz * specularIntensity(viewNormal, viewDir, shininess, dir);
}

// Ensure lights with bounds crossing the far cluster plane fade out.
// Without this there will be a hard cutoff where objects outside the cluster far plane are not lit.
float clusterFade(vec3 viewPos, float radius) {
#if @lightingMethodClustered
    if (-viewPos.z >= clusterFar)
        return 0.0;
    if (!pointLightDistanceLimited)
        return 1.0;
    return 1.0 - fade(clamp((-viewPos.z - (clusterFar - radius)) / radius, 0.0, 1.0));
#else
    return 1.0;
#endif
}

vec3 vectorToEmitter(PointLight light, vec3 viewPos) {
    vec3 toLight = light.position.xyz - viewPos;
    if (light.tubeAxis.w > 0.0) {
        vec3 axis = light.tubeAxis.xyz;
        toLight += axis * clamp(-dot(toLight, axis), -light.tubeAxis.w, light.tubeAxis.w);
    }
    return toLight;
}

float emitterFacing(PointLight light, vec3 lightDir) {
    if (light.tubeAxis.w <= 0.0)
        return 1.0;
    // The fixture backing blocks rear emission. Feather the grazing angles.
    return smoothstep(0.0, 0.4, dot(light.tubeFacing.xyz, -lightDir));
}

vec3 tubeWallBounce(PointLight light, vec3 toEmitter, float emitterDistance, vec3 viewNormal) {
    // Approximate broad reflected light from the room in front of the fixture.
    // Keep it diffuse so it fills the stone without putting a highlight back around the tube.
    vec3 facing = light.tubeFacing.xyz;
    float receiverWeight = max(dot(viewNormal, facing), 0.0);
    if (receiverWeight <= 0.0)
        return vec3(0.0);

    float spread = 0.45 * light.radius;
    vec3 toBounce = toEmitter + facing * spread;
    float bounceDistance = max(length(toBounce), spread);
    float incidence = max(dot(viewNormal, toBounce) / bounceDistance, 0.0);
    float edgeFade = 1.0 - smoothstep(0.7, 1.0, emitterDistance / light.radius);
    return light.diffuse.xyz * (0.20 * receiverWeight * incidence * edgeFade * calcAttenuation(light, bounceDistance));
}

void calcPointLighting(PointLight light, vec3 viewDir, vec3 viewPos, vec3 viewNormal, float shininess, float visibility, inout vec3 diffuseLight, inout vec3 ambientLight, inout vec3 specularLight) {
    vec3 lightPos = vectorToEmitter(light, viewPos);
    float lightDistance = length(lightPos);

    // cull point lighting by radius, light is guaranteed to not fall outside this bound with our cutoff
#if !@classicFalloff
    if (lightDistance > light.radius)
        return;
#endif

    vec3 lightDir = lightPos / max(lightDistance, 1e-4);

    float fade = clusterFade(viewPos, light.radius);
    float facing = emitterFacing(light, lightDir);
    float attenuation = calcAttenuation(light, max(lightDistance, 1e-4)) * fade * facing;

    float directAttenuation = attenuation * visibility;
    diffuseLight += light.diffuse.xyz * lambert(viewNormal, lightDir, viewDir) * directAttenuation;
    if (light.tubeAxis.w > 0.0)
        diffuseLight += tubeWallBounce(light, lightPos, lightDistance, viewNormal) * fade;
    ambientLight += light.ambient.xyz * attenuation;
    specularLight += light.specular.xyz * specularIntensity(viewNormal, viewDir, shininess, lightDir) * directAttenuation;
}

#endif
