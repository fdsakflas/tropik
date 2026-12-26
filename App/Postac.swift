import MetalKit
import SwiftUI

/// Ruch, siatka i korekty kształtu przygotowane przez narzedzia/postac.js.
struct PostacOpis: Decodable {
    struct Korekta: Decodable { let count, frames, index, position, normal: Int }
    struct Cwiczenie: Decodable {
        let pose, fix: String, heat: Int, props: [String]
        let min, max, floor, key, rim, target: [Float], views: [[Float]]
    }
    let frames, bones, vertexCount, vertices, indexCount, indices, bodyVertices: Int
    let body: [Int], parts: [String: [Int]], poses: [String: Int], fixes: [String: Korekta]
    let exercises: [String: Cwiczenie], colors: [String: Int]
}

private struct Uniforms {
    var vp = matrix_identity_float4x4, lp = matrix_identity_float4x4
    var eye = SIMD4<Float>(), keyDir = SIMD4<Float>(), rimDir = SIMD4<Float>(), floorPos = SIMD4<Float>()
    var body = SIMD4<Float>(), heat = SIMD4<Float>(), cloth = SIMD4<Float>(), trim = SIMD4<Float>()
    var n = SIMD4<UInt32>(), f = SIMD4<UInt32>(), w = SIMD4<Float>()
}

/// Faza ruchu ćwiczenia: położenie 0...1 i podpis, na przykład „W dół 2”.
func fazaRuchu(_ c: Cwiczenie, _ s: Double) -> (p: Double, slowo: String) {
    if c.hold {
        let t = s.truncatingRemainder(dividingBy: 30)
        return (0.5 - 0.5 * cos(s * 1.6), "Trzymaj \(Int((30 - t).rounded(.up))) s")
    }
    let (u, a, d, b) = (c.tempo[0], c.tempo[1], c.tempo[2], c.tempo[3])
    var t = s.truncatingRemainder(dividingBy: u + a + d + b)
    if t < u { let x = t / u; return (x * x * x * (x * (6 * x - 15) + 10), c.words[0]) }
    t -= u
    if t < a { return (1, c.words[1]) }
    t -= a
    if t < d {
        let x = t / d
        return (1 - (0.45 * x + 0.55 * x * x * (3 - 2 * x) - 0.45 * sin(2 * .pi * x) / (2 * .pi)), "\(c.words[2]) \(Int((d - t).rounded(.up)))")
    }
    return (0, c.words[3])
}

@MainActor
final class PostacRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    var slowo: (String) -> Void = { _ in }
    private let queue: MTLCommandQueue, opis: PostacOpis, dane: Data, bufor: MTLBuffer
    private let figura, cien, podloga: MTLRenderPipelineState, glebia, bezZapisu: MTLDepthStencilState, mapa: MTLTexture
    private var cwiczenie: Cwiczenie?, scena: PostacOpis.Cwiczenie?, butelki = true
    private var dPozycje: MTLBuffer?, dNormalne: MTLBuffer?, korekta: PostacOpis.Korekta?
    private var obrot: Float = 0, wznios: Float = 0.3, widok = 0
    private var poczatek = CACurrentMediaTime(), ostatnie = ""

    init?(view: MTKView) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let json = Bundle.main.url(forResource: "postac", withExtension: "json"), let bin = Bundle.main.url(forResource: "postac", withExtension: "bin"),
              let opis = try? JSONDecoder().decode(PostacOpis.self, from: Data(contentsOf: json)), let dane = try? Data(contentsOf: bin),
              let bufor = dane.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: dane.count) }) else { return nil }
        view.device = device
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.depthStencilPixelFormat = .depth32Float
        view.sampleCount = 4
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.isOpaque = false
        view.backgroundColor = .clear
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: 1024, height: 1024, mipmapped: false)
        t.usage = [.renderTarget, .shaderRead]
        t.storageMode = .private
        let ds = MTLDepthStencilDescriptor()
        ds.depthCompareFunction = .less
        ds.isDepthWriteEnabled = true
        let glebia = device.makeDepthStencilState(descriptor: ds)
        ds.isDepthWriteEnabled = false
        do {
            let lib = try device.makeLibrary(source: postacShader, options: nil)
            func potok(_ v: String, _ f: String?) throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = lib.makeFunction(name: v)
                d.depthAttachmentPixelFormat = .depth32Float
                if let f {
                    d.fragmentFunction = lib.makeFunction(name: f)
                    d.rasterSampleCount = 4
                    let c = d.colorAttachments[0]!
                    c.pixelFormat = .bgra8Unorm_srgb
                    c.isBlendingEnabled = true
                    c.sourceRGBBlendFactor = .sourceAlpha
                    c.destinationRGBBlendFactor = .oneMinusSourceAlpha
                    c.sourceAlphaBlendFactor = .one
                    c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
                }
                return try device.makeRenderPipelineState(descriptor: d)
            }
            figura = try potok("figura", "figuraKolor")
            cien = try potok("cienFigury", nil)
            podloga = try potok("podloga", "podlogaKolor")
        } catch {
            print("Postać 3D: \(error)")
            return nil
        }
        guard let glebia, let bezZapisu = device.makeDepthStencilState(descriptor: ds), let mapa = device.makeTexture(descriptor: t) else { return nil }
        (self.device, self.queue, self.opis, self.dane, self.bufor, self.glebia, self.bezZapisu, self.mapa) = (device, queue, opis, dane, bufor, glebia, bezZapisu, mapa)
        super.init()
        view.delegate = self
    }

    func wybierz(_ c: Cwiczenie, butelki: Bool) {
        self.butelki = butelki
        guard c.id != cwiczenie?.id, let s = opis.exercises[c.id] else { return }
        (cwiczenie, scena, widok, poczatek) = (c, s, 0, CACurrentMediaTime())
        ustaw(s.views[0])
        wczytajKorekte(s.fix)
    }

    func nastepnyWidok() {
        guard let s = scena else { return }
        widok = (widok + 1) % s.views.count
        ustaw(s.views[widok])
    }

    func obroc(_ dx: Float, _ dy: Float) {
        obrot -= dx * 0.01
        wznios = min(1.3, max(0.03, wznios + dy * 0.008))
    }

    private func ustaw(_ v: [Float]) {
        obrot = atan2(v[0], v[2])
        wznios = asin(min(1, v[1]))
    }

    /// Korekta zapisana jest tylko dla wierzchołków, które się zmieniają. Karta graficzna dostaje pełną tablicę.
    private func wczytajKorekte(_ k: String) {
        let n = opis.bodyVertices
        korekta = opis.fixes[k]
        let f = korekta?.frames ?? 2
        guard let p = device.makeBuffer(length: n * f * 8), let q = device.makeBuffer(length: n * f * 4) else { return }
        if let c = korekta {
            let po = p.contents().bindMemory(to: Int16.self, capacity: n * f * 4), no = q.contents().bindMemory(to: Int8.self, capacity: n * f * 4)
            dane.withUnsafeBytes { raw in
                for klatka in 0..<f {
                    for i in 0..<c.count {
                        let v = Int(raw.loadUnaligned(fromByteOffset: c.index + i * 2, as: UInt16.self)), z = klatka * c.count + i
                        for e in 0..<3 {
                            po[(klatka * n + v) * 4 + e] = raw.loadUnaligned(fromByteOffset: c.position + (z * 3 + e) * 2, as: Int16.self)
                            no[(klatka * n + v) * 4 + e] = raw.loadUnaligned(fromByteOffset: c.normal + z * 3 + e, as: Int8.self)
                        }
                    }
                }
            }
        }
        (dPozycje, dNormalne) = (p, q)
    }

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    nonisolated func draw(in view: MTKView) { MainActor.assumeIsolated { rysuj(view) } }

    private func rysuj(_ view: MTKView) {
        guard let c = cwiczenie, let s = scena, let dPozycje, let dNormalne, view.drawableSize.height > 0,
              let koniec = view.currentRenderPassDescriptor, let obraz = view.currentDrawable, let bufKomend = queue.makeCommandBuffer() else { return }
        let faza = fazaRuchu(c, CACurrentMediaTime() - poczatek)
        if faza.slowo != ostatnie { ostatnie = faza.slowo; slowo(faza.slowo) }
        var u = uniformy(s, Float(faza.p), Float(view.drawableSize.width / view.drawableSize.height))

        let zakresy = [opis.body] + s.props.compactMap { opis.parts[butelki && ($0 == "dbL" || $0 == "dbR") ? $0 + "_butelka" : $0] }
        func figury(_ e: MTLRenderCommandEncoder) {
            e.setVertexBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
            e.setVertexBuffer(bufor, offset: opis.vertices, index: 1)
            e.setVertexBuffer(bufor, offset: opis.poses[s.pose] ?? 0, index: 2)
            e.setVertexBuffer(dPozycje, offset: 0, index: 3)
            e.setVertexBuffer(dNormalne, offset: 0, index: 4)
            for z in zakresy {
                e.drawIndexedPrimitives(type: .triangle, indexCount: z[1], indexType: .uint16, indexBuffer: bufor, indexBufferOffset: opis.indices + z[0] * 2)
            }
        }
        let p = MTLRenderPassDescriptor()
        p.depthAttachment.texture = mapa
        p.depthAttachment.loadAction = .clear
        p.depthAttachment.storeAction = .store
        p.depthAttachment.clearDepth = 1
        if let e = bufKomend.makeRenderCommandEncoder(descriptor: p) {
            e.setRenderPipelineState(cien)
            e.setDepthStencilState(glebia)
            figury(e)
            e.endEncoding()
        }
        if let e = bufKomend.makeRenderCommandEncoder(descriptor: koniec) {
            e.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
            e.setFragmentTexture(mapa, index: 0)
            e.setRenderPipelineState(figura)
            e.setDepthStencilState(glebia)
            e.setVertexBuffer(bufor, offset: s.heat, index: 5)
            figury(e)
            e.setRenderPipelineState(podloga)
            e.setDepthStencilState(bezZapisu)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
            e.endEncoding()
        }
        bufKomend.present(obraz)
        bufKomend.commit()
    }

    private func uniformy(_ s: PostacOpis.Cwiczenie, _ p: Float, _ proporcje: Float) -> Uniforms {
        var u = Uniforms()
        func klatki(_ ile: Int) -> (UInt32, UInt32, Float) {
            let f = Float(ile - 1), a = min(f - 1, (p * f).rounded(.down))
            return (UInt32(a), UInt32(a) + 1, p * f - a)
        }
        let m = klatki(opis.frames), k = klatki(korekta?.frames ?? 2)
        u.n = [UInt32(opis.bones), UInt32(opis.bodyVertices), 0, 0]
        u.f = [m.0, m.1, k.0, k.1]
        u.w = [m.2, k.2, 0, 0]
        let lo = SIMD3(s.min[0], s.min[1], s.min[2]), hi = SIMD3(s.max[0], s.max[1], s.max[2]), srodek = (lo + hi) / 2
        let v = SIMD3(sin(obrot) * cos(wznios), sin(wznios), cos(obrot) * cos(wznios))
        let prawo = normalize(cross(SIMD3<Float>(0, 1, 0), v)), gora = cross(v, prawo), t = tan(Float.pi * 14 / 180)
        var d: Float = 1
        for i in 0..<8 {
            let q = SIMD3(i & 1 == 0 ? lo.x : hi.x, i & 2 == 0 ? lo.y : hi.y, i & 4 == 0 ? lo.z : hi.z) - srodek, dz = dot(q, v)
            d = max(d, dz + abs(dot(q, prawo)) / (t * proporcje) * 1.04, dz + abs(dot(q, gora)) / t * 1.04)
        }
        let oko = srodek + v * d, cel = SIMD3(s.target[0], s.target[1], s.target[2])
        let glowne = SIMD3(s.key[0], s.key[1], s.key[2]), tylne = SIMD3(s.rim[0], s.rim[1], s.rim[2])
        let near: Float = 0.1, far: Float = 40, z = far / (near - far)
        u.vp = float4x4(columns: ([1 / (t * proporcje), 0, 0, 0], [0, 1 / t, 0, 0], [0, 0, z, -1], [0, 0, z * near, 0])) * patrz(oko, srodek)
        // rzut równoległy lampy: szerokość 3,4, góra 1,9, dół -1,7, od 0,5 do 10 m
        u.lp = float4x4(columns: ([1 / 1.7, 0, 0, 0], [0, 2 / 3.6, 0, 0], [0, 0, -1 / 9.5, 0], [0, -0.2 / 3.6, -0.5 / 9.5, 1])) * patrz(glowne, cel)
        u.eye = SIMD4(oko, 1)
        u.keyDir = SIMD4(normalize(glowne - cel), 0)
        u.rimDir = SIMD4(normalize(tylne - cel), 0)
        u.floorPos = [s.floor[0], s.floor[1], s.floor[2], 0]
        func kolor(_ n: String) -> SIMD4<Float> {
            let h = opis.colors[n] ?? 0
            return SIMD4(pow(Float(h >> 16 & 255) / 255, 2.2), pow(Float(h >> 8 & 255) / 255, 2.2), pow(Float(h & 255) / 255, 2.2), 1)
        }
        (u.body, u.heat, u.cloth, u.trim) = (kolor("body"), kolor("heat"), kolor("cloth"), kolor("trim"))
        return u
    }

    private func patrz(_ oko: SIMD3<Float>, _ cel: SIMD3<Float>) -> float4x4 {
        let z = normalize(oko - cel), x = normalize(cross(SIMD3<Float>(0, 1, 0), z)), y = cross(z, x)
        return float4x4(columns: ([x.x, y.x, z.x, 0], [x.y, y.y, z.y, 0], [x.z, y.z, z.z, 0], [-dot(x, oko), -dot(y, oko), -dot(z, oko), 1]))
    }
}

/// Postać pokazująca ćwiczenie. Przeciągnięcie palcem ją obraca.
struct PostacView: UIViewRepresentable {
    let cwiczenie: Cwiczenie, butelki: Bool, widok: Int
    @Binding var slowo: String

    @MainActor
    final class Koordynator: NSObject {
        var renderer: PostacRenderer?, widok = 0
        @objc func przesun(_ g: UIPanGestureRecognizer) {
            let t = g.translation(in: g.view)
            renderer?.obroc(Float(t.x), Float(t.y))
            g.setTranslation(.zero, in: g.view)
        }
    }

    func makeCoordinator() -> Koordynator { Koordynator() }

    func makeUIView(context: Context) -> MTKView {
        let v = MTKView()
        context.coordinator.renderer = PostacRenderer(view: v)
        v.addGestureRecognizer(UIPanGestureRecognizer(target: context.coordinator, action: #selector(Koordynator.przesun)))
        v.isAccessibilityElement = true
        return v
    }

    func updateUIView(_ v: MTKView, context: Context) {
        let r = context.coordinator.renderer
        v.accessibilityLabel = "Animacja: \(cwiczenie.name)"
        r?.slowo = { s in Task { @MainActor in slowo = s } }
        r?.wybierz(cwiczenie, butelki: butelki)
        if context.coordinator.widok != widok { context.coordinator.widok = widok; r?.nastepnyWidok() }
    }
}
