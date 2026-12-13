//
//  CombatEffects.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SpriteKit
import SwiftUI

@MainActor
struct CombatEffects {
    enum Kind: String {
        case shotTrail, impact, flightTrail, wallBurst, transformation
    }

    struct Recipe: Decodable {
        let color: String
        let rate: CGFloat
        let count: Int
        let lifetime: CGFloat
        let speed: CGFloat
        let scale: CGFloat

        var valid: Bool {
            color.count == 6 && UInt32(color, radix: 16) != nil
                && (1...600).contains(rate) && (0...96).contains(count)
                && (0.05...2).contains(lifetime) && (0...300).contains(speed)
                && (0.05...1).contains(scale)
        }
    }

    private let recipes: [String: Recipe]
    private let texture: SKTexture?
    private let reducedMotion: Bool

    init(bundle: Bundle = .main, reducedMotion: Bool) {
        self.reducedMotion = reducedMotion
        if let url = bundle.url(forResource: "Effects", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode(
                [String: Recipe].self,
                from: data
            )
        {
            recipes = decoded.filter { $0.value.valid }
        } else {
            recipes = [:]
        }
        texture = Self.makeTexture()
    }

    func emitter(for kind: Kind, target: SKNode) -> SKEmitterNode? {
        guard let recipe = recipes[kind.rawValue], let texture,
            let rgb = UInt32(recipe.color, radix: 16),
            recipe.count > 0 || !reducedMotion
        else { return nil }

        let emitter = SKEmitterNode()
        emitter.particleTexture = texture
        emitter.particleColor = SKColor(
            red: CGFloat((rgb >> 16) & 255) / 255,
            green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255,
            alpha: 1
        )
        emitter.particleColorBlendFactor = 1
        emitter.particleBlendMode = .add
        emitter.particleBirthRate = recipe.rate
        emitter.numParticlesToEmit =
            reducedMotion ? max(1, recipe.count / 3) : recipe.count
        emitter.particleLifetime = recipe.lifetime
        emitter.particleLifetimeRange = recipe.lifetime * 0.35
        emitter.particleSpeed =
            reducedMotion ? recipe.speed * 0.35 : recipe.speed
        emitter.particleSpeedRange = emitter.particleSpeed * 0.6
        emitter.emissionAngleRange = .pi * 2
        emitter.particleScale = recipe.scale
        emitter.particleScaleRange = recipe.scale * 0.50
        emitter.particleScaleSpeed = -recipe.scale * 0.6
        emitter.particleAlpha = 0.7
        emitter.particleAlphaSpeed = -0.65 / recipe.lifetime
        emitter.particlePositionRange = CGVector(dx: 4, dy: 4)
        emitter.particleZPosition = 3_120
        emitter.targetNode = target
        return emitter
    }

    func burst(_ kind: Kind, at position: CGPoint, in world: SKNode) {
        guard let emitter = emitter(for: kind, target: world),
            emitter.numParticlesToEmit > 0
        else { return }
        emitter.position = position
        world.addChild(emitter)
        let emissionTime =
            CGFloat(emitter.numParticlesToEmit) / emitter.particleBirthRate
        emitter.run(
            .sequence([
                .wait(
                    forDuration: emissionTime + emitter.particleLifetime
                        + emitter.particleLifetimeRange + 0.08
                ),
                .removeFromParent(),
            ])
        )
    }

    private static func makeTexture() -> SKTexture? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard
            let context = CGContext(
                data: nil,
                width: 24,
                height: 24,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ),
            let gradient = CGGradient(
                colorsSpace: colorSpace,
                colors: [
                    SKColor.white.cgColor,
                    SKColor.white.withAlphaComponent(0).cgColor,
                ] as CFArray,
                locations: [0, 1]
            )
        else { return nil }

        let center = CGPoint(x: 12, y: 12)
        context.drawRadialGradient(
            gradient,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: 12,
            options: []
        )
        return context.makeImage().map(SKTexture.init(cgImage:))
    }

    static func ghostShader() -> SKShader {
        SKShader(
            source: """
                void main() {
                    vec2 uv = v_tex_coord;
                    vec2 pixel = vec2(0.018, 0.013);
                    float body = texture2D(u_texture, uv).a;
                    float outer = max(
                        max(texture2D(u_texture, uv + vec2(pixel.x, 0.0)).a,
                            texture2D(u_texture, uv - vec2(pixel.x, 0.0)).a),
                        max(texture2D(u_texture, uv + vec2(0.0, pixel.y)).a,
                            texture2D(u_texture, uv - vec2(0.0, pixel.y)).a));
                    float glow = max(0.0, outer - body) * 0.84 * v_color_mix.a;
                    vec4 figure = SKDefaultShading() * 0.56;
                    gl_FragColor = figure + vec4(vec3(0.38, 1.0, 0.76) * glow, glow) * (1.0 - figure.a);
                }
                """
        )
    }
    static func invisibilityShader(reducedMotion: Bool) -> SKShader {
        let shader = SKShader(
            source: """
                void main() {
                    vec2 uv = v_tex_coord;
                    float time = u_time * u_motion;
                    float body = texture2D(u_texture, uv).a;
                    vec2 stepSize = vec2(0.030, 0.021);
                    float neighbor = max(
                        max(texture2D(u_texture, uv + vec2(stepSize.x, 0.0)).a,
                            texture2D(u_texture, uv - vec2(stepSize.x, 0.0)).a),
                        max(texture2D(u_texture, uv + vec2(0.0, stepSize.y)).a,
                            texture2D(u_texture, uv - vec2(0.0, stepSize.y)).a));
                    float edge = max(0.0, neighbor - body);
                    float wave = 0.5 + 0.5 * sin(uv.y * 24.0 + uv.x * 5.0 - time * 3.5);
                    float shimmer = pow(wave, 7.0) * body;
                    vec3 tint = mix(u_violet, u_cyan, wave);
                    float alpha = min(1.0, edge * 0.95 + body * 0.07 + shimmer * 0.28);
                    gl_FragColor = vec4(tint * alpha, alpha) * v_color_mix.a;
                }
                """
        )
        shader.uniforms = [
            SKUniform(name: "u_violet", vectorFloat3: components(.ghostViolet)),
            SKUniform(name: "u_cyan", vectorFloat3: components(.ghostCyan)),
            SKUniform(name: "u_motion", float: reducedMotion ? 0 : 1),
        ]
        return shader
    }

    private static func components(_ color: Color) -> SIMD3<Float> {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        SKColor(color).getRed(&red, green: &green, blue: &blue, alpha: nil)
        return SIMD3(Float(red), Float(green), Float(blue))
    }
}
