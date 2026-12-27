import SwiftUI
import WebKit
import AVFoundation

@main
struct Dalga: App {
    var body: some Scene { WindowGroup { Home() } }
}

struct Home: View {
    @StateObject private var lib = Library()
    @State private var section = 0
    @State private var destination: URL?
    private var music: Bool { section == 1 }
    @AppStorage("filter") private var filter = true
    @AppStorage("backgroundTest") private var backgroundTest = false
    @State private var refresh = 0
    @State private var failure: String?
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "waveform").foregroundStyle(.mint)
                Text("Dalğa").font(.title3.bold())
                Spacer()
                if section != 2 {
                if music {
                    Button { backgroundTest.toggle() } label: {
                        Image(systemName:backgroundTest ? "moon.fill" : "moon").frame(width:36,height:44)
                    }.accessibilityLabel("Arxa fon sınağı").tint(.mint)
                }
                Button { lib.bookmark() } label: {
                    Image(systemName:"bookmark").frame(width:44,height:44)
                }.accessibilityLabel("Keçidi saxla").tint(.mint)
                Button { filter.toggle() } label: {
                    Label(filter ? "Filtr aktiv" : "Filtr bağlı",
                          systemImage: filter ? "checkmark.shield.fill" : "shield.slash")
                        .font(.subheadline.weight(.medium)).padding(9)
                        .background(.thinMaterial, in: Capsule())
                }.tint(filter ? Color.mint : Color.orange)
                } else { Text("Kitabxana").foregroundStyle(.mint) }
            }.padding(.horizontal).padding(.vertical, 6)
            if section != 2, let error = failure {
                Text(error).font(.footnote).padding(8)
            }
            if section == 2 {
                Shelf(lib:lib) { url in
                    lib.stop()
                    destination = url
                    section = url.host == "music.youtube.com" ? 1 : 0
                }.frame(maxHeight:.infinity)
            } else {
            Browser(backgroundTest:backgroundTest, music: music, filter: filter, failure: $failure, lib:lib, destination:destination)
                .id("\(backgroundTest)-\(music)-\(filter)-\(refresh)")
            }
            HStack {
                Picker("Bölmə", selection: Binding(get:{ section },set:{ value in
                    if value != section { lib.stop(); destination = nil; section = value }
                })) {
                    Text("YouTube").tag(0)
                    Text("Music").tag(1)
                    Text("Kitabxana").tag(2)
                }.pickerStyle(.segmented)
                if section != 2 { Button { destination = nil; refresh += 1 } label: {
                    Image(systemName: "arrow.clockwise").frame(width:44,height:44)
                }.tint(.mint).accessibilityLabel("Ana səhifəni yenilə") }
            }.padding(.horizontal).padding(.vertical,4)
        }.preferredColorScheme(.dark)
        .alert("Dalğa",isPresented:Binding(get:{lib.message != nil},set:{if !$0 {lib.message = nil}})) {
            Button("Oldu") { lib.message = nil }
        } message: { Text(lib.message ?? "") }
    }
}

struct Browser: UIViewRepresentable {
    let backgroundTest: Bool
    let music: Bool
    let filter: Bool
    @Binding var failure: String?
    let lib: Library
    let destination: URL?
    func makeCoordinator() -> Delegate { Delegate($failure) }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.defaultWebpagePreferences.preferredContentMode = music ? .desktop : .mobile
        let js = Bundle.main.url(forResource:"Dalga.user", withExtension:"js")
            .flatMap { try? String(contentsOf:$0, encoding:.utf8) }
        if filter, let js = js {
            config.userContentController.addUserScript(WKUserScript(source:js, injectionTime:.atDocumentStart, forMainFrameOnly:true))
        }
        if music && backgroundTest,
           let file = Bundle.main.url(forResource:"Background",withExtension:"js"),
           let code = try? String(contentsOf:file,encoding:.utf8) {
            config.userContentController.addUserScript(WKUserScript(source:code,injectionTime:.atDocumentStart,forMainFrameOnly:true))
        }
        let web = WKWebView(frame:.zero, configuration:config)
        web.navigationDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        lib.web = web
        let target = destination ?? URL(string: music ? "https://music.youtube.com/" : "https://m.youtube.com/")!
        let delegate = context.coordinator
        DispatchQueue.main.async {
            delegate.failure.wrappedValue = filter && js == nil ? "Filtr tapılmadı" : nil
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            web.load(URLRequest(url:target))
        }
        return web
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
    static func dismantleUIView(_ web: WKWebView, coordinator: Delegate) {
        web.navigationDelegate = nil
        web.stopLoading()
        web.pauseAllMediaPlayback(completionHandler:nil)
    }
    final class Delegate: NSObject, WKNavigationDelegate {
        let failure: Binding<String?>
        init(_ failure: Binding<String?>) { self.failure = failure }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard action.targetFrame?.isMainFrame != false else { decisionHandler(.allow); return }
            guard let url = action.request.url, url.scheme == "https",
                  let host = url.host, host == "youtube.com" || host.hasSuffix(".youtube.com") ||
                  ["accounts.google.com","consent.google.com"].contains(host) else {
                decisionHandler(.cancel); return
            }
            if action.targetFrame == nil { decisionHandler(.cancel); webView.load(action.request); return }
            decisionHandler(.allow)
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled {
                failure.wrappedValue = "Səhifə açılmadı. İnterneti yoxla və yenilə."
            }
        }
    }
}
