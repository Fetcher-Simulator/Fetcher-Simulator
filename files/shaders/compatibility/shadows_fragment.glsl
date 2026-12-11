#define SHADOWS @shadows_enabled

#if SHADOWS
    uniform bool omw_DirectionalShadowsActive;
    uniform float maximumShadowMapDistance;
    uniform float shadowFadeStart;
    uniform vec2 shadowMapTexelSize;
    uniform vec2 firstShadowMapTexelSize;
    uniform bool playerShadowFocus;
    @foreach shadow_texture_unit_index @shadow_texture_unit_list
        uniform sampler2DShadow shadowTexture@shadow_texture_unit_index;
        varying vec4 shadowSpaceCoords@shadow_texture_unit_index;

#if @perspectiveShadowMaps
        varying vec4 shadowRegionCoords@shadow_texture_unit_index;
#endif
    @endforeach

    float directionalShadowTap(sampler2DShadow map, vec3 uvz, vec2 offset, vec2 texelSize, vec2 depthGradient)
    {
        float receiverDepth = uvz.z + dot(depthGradient, offset) - 0.00000025;
        return shadow2D(map, vec3(uvz.xy + offset * texelSize, receiverDepth)).r;
    }

    vec3 directionalFilterWeights(float phase, float blend)
    {
        vec3 linearWeights = vec3(max(-phase, 0.0), 1.0 - abs(phase), max(phase, 0.0));
        vec3 tentWeights = vec3(0.5 * (0.5 - phase) * (0.5 - phase),
            0.75 - phase * phase, 0.5 * (0.5 + phase) * (0.5 + phase));
        return mix(linearWeights, tentWeights, blend);
    }

    float filterMagnifiedDirectionalShadow(sampler2DShadow map, vec3 uvz, vec2 texelSize, vec2 gradient, vec2 blend,
        out vec2 shadowEdgeGradient)
    {
        vec2 phase = fract(uvz.xy / texelSize) - 0.5;
        vec3 wx = directionalFilterWeights(phase.x, blend.x);
        vec3 wy = directionalFilterWeights(phase.y, blend.y);
        float visibility = 0.0;
        shadowEdgeGradient = vec2(0.0);
        for (int y = 0; y < 3; ++y)
        {
            for (int x = 0; x < 3; ++x)
            {
                vec2 offset = vec2(float(x - 1), float(y - 1)) - phase;
                float lit = directionalShadowTap(map, uvz, offset, texelSize, gradient);
                visibility += wx[x] * wy[y] * lit;
                shadowEdgeGradient += vec2(float(x - 1) * wy[y], float(y - 1) * wx[x]) * lit;
            }
        }
        return visibility;
    }

    vec4 directionalCubicWeights(float phase)
    {
        float inversePhase = 1.0 - phase;
        return vec4(inversePhase * inversePhase * inversePhase,
            4.0 - 6.0 * phase * phase + 3.0 * phase * phase * phase,
            4.0 - 6.0 * inversePhase * inversePhase + 3.0 * inversePhase * inversePhase * inversePhase,
            phase * phase * phase) / 6.0;
    }

    float filterDirectionalShadowEdge(sampler2DShadow map, vec3 uvz, vec2 texelSize, vec2 gradient, vec2 blend,
        vec2 shadowEdgeGradient, vec2 tx, vec2 ty, out vec2 straightEdge)
    {
        straightEdge = vec2(0.0);
        vec2 phase = fract(uvz.xy / texelSize - 0.5);
        bool transpose = abs(shadowEdgeGradient.y) > abs(shadowEdgeGradient.x);
        vec2 edgePhase = transpose ? phase.yx : phase;
        vec2 edgeBlend = transpose ? blend.yx : blend;
        vec4 wx = mix(vec4(0.0, 1.0 - edgePhase.x, edgePhase.x, 0.0),
            directionalCubicWeights(edgePhase.x), edgeBlend.x);
        vec4 wy = mix(vec4(0.0, 1.0 - edgePhase.y, edgePhase.y, 0.0),
            directionalCubicWeights(edgePhase.y), edgeBlend.y);
        float direction = (transpose ? shadowEdgeGradient.y : shadowEdgeGradient.x) < 0.0 ? -1.0 : 1.0;
        float visibility = 0.0;
        vec3 rowMoments = vec3(0.0);
        vec3 crossingMoments = vec3(0.0);
        float reversals = 0.0;
        for (int y = 0; y < 6; ++y)
        {
            float row = float(y - 2) - edgePhase.y;
            float rowCoverage = y > 0 && y < 5 ? wy[y - 1] : 0.0;
            float count = 0.0;
            float previous = direction > 0.0 ? 0.0 : 1.0;
            float reversal = 0.0;
            for (int x = 0; x < 4; ++x)
            {
                vec2 offset = vec2(float(x - 1) - edgePhase.x, row);
                float lit = directionalShadowTap(map, uvz, transpose ? offset.yx : offset, texelSize, gradient);
                visibility += wx[x] * rowCoverage * lit;
                count += lit;
                reversal = max(reversal, (previous - lit) * direction);
                previous = lit;
            }
            float rowWeight = 1.0 - smoothstep(2.1, 3.0, abs(row));
            reversals += rowWeight * reversal;
            // A monotonic row has one silhouette crossing, halfway between its lit and blocked texels.
            if (count > 0.5 && count < 3.5 && reversal < 0.15)
            {
                float crossing = 0.5 - edgePhase.x + direction * (2.0 - count);
                float weight = rowWeight * (1.0 - smoothstep(1.0, 1.8, abs(crossing)));
                rowMoments += weight * vec3(1.0, row, row * row);
                crossingMoments += weight * vec3(crossing, crossing * row, crossing * crossing);
            }
        }
        float determinant = rowMoments.x * rowMoments.z - rowMoments.y * rowMoments.y;
        if (determinant < 0.3)
            return visibility;
        float slope = (rowMoments.x * crossingMoments.y - rowMoments.y * crossingMoments.x) / determinant;
        float intercept = (crossingMoments.x - slope * rowMoments.y) / rowMoments.x;
        float error = max(0.0, (crossingMoments.z - intercept * crossingMoments.x
            - slope * crossingMoments.y) / rowMoments.x);
        vec2 axisStrength = abs(shadowEdgeGradient);
        float alignment = abs(axisStrength.x - axisStrength.y) / max(axisStrength.x + axisStrength.y, 0.001);
        float confidence = smoothstep(0.3, 1.8, determinant) * smoothstep(0.025, 0.1, alignment)
            * (1.0 - smoothstep(0.1, 0.6, reversals))
            * (1.0 - smoothstep(0.12, 0.38, error))
            * smoothstep(0.03, 0.14, abs(slope)) * (1.0 - smoothstep(0.88, 1.18, abs(slope)));
        if (confidence > 0.0)
        {
            vec2 normal = transpose ? vec2(-slope, 1.0) : vec2(1.0, -slope);
            // Resolve the fitted line over one screen pixel rather than widening the penumbra.
            float width = max(0.02, 0.5 * (abs(dot(normal, tx)) + abs(dot(normal, ty))));
            straightEdge = vec2(smoothstep(-width, width, -intercept * direction), confidence);
        }
        return visibility;
    }

    float sampleDirectionalShadow(sampler2DShadow map, vec3 uvz, vec3 dx, vec3 dy, vec2 texelSize, bool worldMap)
    {
        // Find the slope of the receiver's depth in shadow-texel coordinates.
        vec2 tx = dx.xy / texelSize;
        vec2 ty = dy.xy / texelSize;
        float determinant = tx.x * ty.y - tx.y * ty.x;
        if (abs(determinant) <= max(1e-8, 1e-5 * length(tx) * length(ty)))
            return shadow2D(map, uvz).r;
        vec2 gradient = vec2(dx.z * ty.y - dy.z * tx.y, dy.z * tx.x - dx.z * ty.x) / determinant;

        if (worldMap)
        {
            // The inverse footprint gives the screen-space size of a shadow texel along each axis.
            vec2 pixelSpan = vec2(length(vec2(ty.y, tx.y)), length(vec2(ty.x, tx.x))) / abs(determinant);
            vec2 blend = smoothstep(vec2(1.0), vec2(2.5), pixelSpan);
            // Keep the wider filter inside the map at cascade boundaries.
            vec2 margin = min(uvz.xy, 1.0 - uvz.xy) / texelSize;
            blend *= smoothstep(vec2(1.5), vec2(2.5), margin);
            if (max(blend.x, blend.y) > 0.0)
            {
                vec2 shadowEdgeGradient;
                float visibility = filterMagnifiedDirectionalShadow(map, uvz, texelSize, gradient, blend, shadowEdgeGradient);
                // Spend extra samples on magnified edges. Fully lit and fully occluded fragments
                // skip the extra taps on the large surfaces that dominate distant views.
                if (visibility > 0.01 && visibility < 0.99)
                {
                    float projectedTexel = max(pixelSpan.x, pixelSpan.y);
                    float available = smoothstep(3.0, 4.0, min(margin.x, margin.y));
                    float strength = smoothstep(1.6, 3.1, projectedTexel) * available;
                    if (strength > 0.0)
                    {
                        vec2 straightEdge;
                        float edge = filterDirectionalShadowEdge(
                            map, uvz, texelSize, gradient, blend, shadowEdgeGradient, tx, ty, straightEdge);
                        float coverage = smoothstep(0.01, 0.12, min(visibility, 1.0 - visibility));
                        float cubicStrength = smoothstep(3.0, 6.0, projectedTexel) * available;
                        visibility = mix(visibility, edge, cubicStrength * coverage);
                        return mix(visibility, straightEdge.x, straightEdge.y * strength * coverage);
                    }
                }
                return visibility;
            }
        }

        // Compare at texel centers so each comparison uses the receiver depth at that texel.
        vec2 fraction = fract(uvz.xy / texelSize - 0.5);
        float bottom = mix(directionalShadowTap(map, uvz, -fraction, texelSize, gradient),
            directionalShadowTap(map, uvz, vec2(1.0, 0.0) - fraction, texelSize, gradient), fraction.x);
        float top = mix(directionalShadowTap(map, uvz, vec2(0.0, 1.0) - fraction, texelSize, gradient),
            directionalShadowTap(map, uvz, vec2(1.0, 1.0) - fraction, texelSize, gradient), fraction.x);
        return mix(bottom, top, fraction.y);
    }
#endif // SHADOWS

float unshadowedLightRatio(float distance)
{
    float shadowing = 1.0;
#if SHADOWS
    if (!omw_DirectionalShadowsActive)
        return 1.0;
#if @limitShadowMapDistance
    float fade = clamp((distance - shadowFadeStart) / (maximumShadowMapDistance - shadowFadeStart), 0.0, 1.0);
#else
    const float fade = 0.0;
#endif
    float remaining = 1.0;
    float visibility = 0.0;
    @foreach shadow_texture_unit_index @shadow_texture_unit_list
        {
            vec3 shadowXYZ = shadowSpaceCoords@shadow_texture_unit_index.xyz / shadowSpaceCoords@shadow_texture_unit_index.w;
            // Evaluate derivatives before cascade selection so every fragment in the quad participates.
            vec3 shadowDx = dFdx(shadowXYZ);
            vec3 shadowDy = dFdy(shadowXYZ);
#if @perspectiveShadowMaps
            vec3 shadowRegionXYZ = shadowRegionCoords@shadow_texture_unit_index.xyz / shadowRegionCoords@shadow_texture_unit_index.w;
#endif
            if (remaining > 0.0 && fade < 1.0
                && all(lessThan(shadowXYZ, vec3(1.0))) && all(greaterThan(shadowXYZ, vec3(0.0))))
            {
                vec2 margin = min(shadowXYZ.xy, 1.0 - shadowXYZ.xy);
                float coverage = smoothstep(0.0, 0.05, min(margin.x, margin.y));
#if @perspectiveShadowMaps
                vec2 regionMargin = 1.0 - abs(shadowRegionXYZ.xy);
                coverage *= smoothstep(0.0, 0.1, min(regionMargin.x, regionMargin.y));
                coverage *= float(shadowRegionXYZ.z < 1.0);
#endif
                // Keep the last available map at an outer edge when there is no overlapping cascade.
                float weight = remaining * max(coverage, 0.0001);
                vec2 texelSize = @shadow_texture_unit_index == 0 ? firstShadowMapTexelSize : shadowMapTexelSize;
                visibility += weight * sampleDirectionalShadow(
                    shadowTexture@shadow_texture_unit_index, shadowXYZ, shadowDx, shadowDy, texelSize,
                    @shadow_texture_unit_index != 0 || !playerShadowFocus);
                remaining -= weight;
            }
        }
    @endforeach
    if (remaining < 1.0)
        shadowing = visibility / (1.0 - remaining);
#if @limitShadowMapDistance
    shadowing = mix(shadowing, 1.0, fade);
#endif
#endif // SHADOWS
    return shadowing;
}

void applyShadowDebugOverlay()
{
#if SHADOWS && @useShadowDebugOverlay
    if (!omw_DirectionalShadowsActive)
        return;
    bool doneOverlay = false;
    float colourIndex = 0.0;
    @foreach shadow_texture_unit_index @shadow_texture_unit_list
        if (!doneOverlay)
        {
            vec3 shadowXYZ = shadowSpaceCoords@shadow_texture_unit_index.xyz / shadowSpaceCoords@shadow_texture_unit_index.w;
#if @perspectiveShadowMaps
            vec3 shadowRegionXYZ = shadowRegionCoords@shadow_texture_unit_index.xyz / shadowRegionCoords@shadow_texture_unit_index.w;
#endif
            if (all(lessThan(shadowXYZ.xy, vec2(1.0, 1.0))) && all(greaterThan(shadowXYZ.xy, vec2(0.0, 0.0))))
            {
                colourIndex = mod(@shadow_texture_unit_index.0, 3.0);
                if (colourIndex < 1.0)
                    gl_FragData[0].x += 0.1;
                else if (colourIndex < 2.0)
                    gl_FragData[0].y += 0.1;
                else
                    gl_FragData[0].z += 0.1;

                doneOverlay = all(lessThan(shadowXYZ, vec3(0.95, 0.95, 1.0))) && all(greaterThan(shadowXYZ, vec3(0.05, 0.05, 0.0)));
#if @perspectiveShadowMaps
                doneOverlay = doneOverlay && all(lessThan(shadowRegionXYZ.xyz, vec3(1.0, 1.0, 1.0))) && all(greaterThan(shadowRegionXYZ.xy, vec2(-1.0, -1.0)));
#endif
            }
        }
    @endforeach
#endif // SHADOWS
}
