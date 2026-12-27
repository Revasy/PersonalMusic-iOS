import SwiftUI
import MediaPlayer
import AVFoundation
import WebKit
import UniformTypeIdentifiers

struct Entry: Codable, Identifiable {
    var id = UUID()
    var title: String
    var file: String?
    var link: URL?
    var heart = false
    var lists: [String]?
}

@MainActor
final class Library: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var entries: [Entry] = [] {
        didSet { if let data = try? JSONEncoder().encode(entries) { UserDefaults.standard.set(data, forKey:"library2") } }
    }
    @Published var current: Entry?
    @Published var playing = false
    @Published var busy = false
    @Published var message: String?
    weak var web: WKWebView?
    var player: AVAudioPlayer?
    let session = AVAudioSession.sharedInstance()
    let folder = URL.documentsDirectory.appendingPathComponent("Audio")
    var queue: [UUID] = []
    var original: [UUID] = []
    @Published var shuffle = false
    @Published var loop = 0
    @Published var deadline: Date?
    @Published var cover: UIImage?
    private var sleeper: Task<Void,Never>?
    func sleepAfter(_ minutes:Int) {
        sleeper?.cancel()
        deadline = nil
        guard minutes > 0 else { return }
        deadline = Date().addingTimeInterval(Double(minutes * 60))
        sleeper = Task { [weak self] in
            do { try await Task.sleep(for:.seconds(minutes * 60)) } catch { return }
            self?.pause()
            self?.deadline = nil
        }
    }
    func reorder(_ first:UUID?) {
        queue = original
        if shuffle, let first, original.contains(first) {
            queue = [first] + original.filter { $0 != first }.shuffled()
        }
    }
    func start(_ item:Entry, in items:[Entry]) {
        original = items.filter { $0.file != nil }.map { $0.id }
        reorder(item.id)
        play(item)
    }
    func artwork(_ url: URL, id: UUID) async {
        let asset = AVURLAsset(url:url)
        guard let metadata = try? await asset.load(.commonMetadata),
              let field = metadata.first(where: { $0.commonKey == .commonKeyArtwork }),
              let data = try? await field.load(.dataValue),
              let image = UIImage(data:data), current?.id == id else { return }
        cover = image
        publish()
    }
    var download: Task<Void,Never>?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey:"library2"),
           let items = try? JSONDecoder().decode([Entry].self, from:data) { entries = items }
        try? session.setCategory(.playback)
        let c = MPRemoteCommandCenter.shared()
        for command in [c.playCommand,c.pauseCommand,c.togglePlayPauseCommand,c.nextTrackCommand,c.previousTrackCommand] {
            command.addTarget { [weak self] event in
                let cmd = event.command
                DispatchQueue.main.async {
                    guard let self, self.current != nil else { return }
                    if cmd === c.nextTrackCommand { self.step(1) }
                    else if cmd === c.previousTrackCommand { self.step(-1) }
                    else if cmd === c.pauseCommand { self.pause() }
                    else if cmd === c.playCommand { self.resume() }
                    else { self.toggle() }
                }
                return .success
            }
        }
        NotificationCenter.default.addObserver(forName:AVAudioSession.interruptionNotification, object:session, queue:.main) { [weak self] n in
            if n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
                Task { @MainActor in self?.pause() }
            }
        }
        NotificationCenter.default.addObserver(forName:AVAudioSession.routeChangeNotification, object:session, queue:.main) { [weak self] n in
            if n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                Task { @MainActor in self?.pause() }
            }
        }
    }

    func bookmark() {
        guard let url = web?.url, let host = url.host, host == "youtube.com" || host.hasSuffix(".youtube.com") else { return }
        guard !entries.contains(where:{$0.link == url}) else { message = "Keçid artıq saxlanıb"; return }
        entries.insert(Entry(title:web?.title ?? host,link:url),at:0)
        message = "Keçid kitabxanaya əlavə edildi"
    }
    func store(_ source: URL, name: String) throws {
        let ext = (name as NSString).pathExtension.lowercased()
        guard ["mp3","m4a","wav","aac","caf","aiff","flac"].contains(ext),
              let size = try source.resourceValues(forKeys:[.fileSizeKey]).fileSize,
              size > 0, size <= 150_000_000 else { throw CocoaError(.fileReadUnsupportedScheme) }
        let fm = FileManager.default
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        let file = UUID().uuidString + "." + ext
        let dst = folder.appendingPathComponent(file)
        try fm.copyItem(at:source,to:dst)
        do {
            let probe = try AVAudioPlayer(contentsOf:dst)
            guard probe.duration > 0 else { throw CocoaError(.fileReadCorruptFile) }
            entries.insert(Entry(title:(name as NSString).deletingPathExtension,file:file),at:0)
        } catch { try? fm.removeItem(at:dst); throw error }
    }
    func fetch(_ raw:String) {
        guard !busy, let url = URL(string:raw.trimmingCharacters(in:.whitespacesAndNewlines)),
              url.scheme == "https", url.host != nil, url.user == nil, url.password == nil,
              ["mp3","m4a","wav","aac","caf","aiff","flac"].contains(url.pathExtension.lowercased())
        else { message = "Birbaşa HTTPS audio faylı seç"; return }
        busy = true
        download = Task {
            defer { busy = false; download = nil }
            do {
                let client = URLSession(configuration:.ephemeral)
                defer { client.invalidateAndCancel() }
                let (tmp,res) = try await client.download(from:url)
                defer { try? FileManager.default.removeItem(at:tmp) }
                try Task.checkCancellation()
                guard let http = res as? HTTPURLResponse, http.statusCode == 200,
                      http.url?.scheme == "https" else { throw URLError(.badServerResponse) }
                try store(tmp,name:url.lastPathComponent)
                message = "Endirmə tamamlandı"
            } catch { if !Task.isCancelled { message = "Audio endirilmədi. Linki, fayl formatını və ölçüsünü yoxla." } }
        }
    }
    func erase(_ item:Entry) {
        if current?.id == item.id { stop() }
        if let file = item.file {
            let url = folder.appendingPathComponent(file)
            do { if FileManager.default.fileExists(atPath:url.path) { try FileManager.default.removeItem(at:url) } }
            catch { message = "Fayl silinmədi"; return }
        }
        entries.removeAll { $0.id == item.id }
        original.removeAll { $0 == item.id }
        queue.removeAll { $0 == item.id }
    }
    func play(_ item:Entry) {
        guard let file = item.file else { return }
        stop()
        do {
            player = try AVAudioPlayer(contentsOf:folder.appendingPathComponent(file))
            player?.delegate = self
            current = item
            Task { await artwork(folder.appendingPathComponent(file), id:item.id) }
            resume()
        } catch { message = "Faylı oxumaq olmur" }
    }
    func resume() {
        guard let p = player else { return }
        do {
            try session.setCategory(.playback)
            try session.setActive(true)
            guard p.play() else { throw CocoaError(.fileReadCorruptFile) }
            playing = true
            publish()
        } catch { stop(); message = "Səs başladılmadı" }
    }
    func toggle() { if playing { pause() } else { resume() } }
    func pause() { player?.pause(); playing = false; publish() }
    func stop() {
        guard player != nil else { return }
        player?.stop(); player = nil; cover = nil; current = nil; playing = false
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? session.setActive(false,options:.notifyOthersOnDeactivation)
    }
    func publish() {
        guard let p = player, let track = current else { return }
        var info: [String:Any] = [
            MPMediaItemPropertyTitle:track.title, MPMediaItemPropertyPlaybackDuration:p.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime:p.currentTime,
            MPNowPlayingInfoPropertyPlaybackRate:playing ? 1.0 : 0.0]
        if let image = cover {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize:image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
    func step(_ delta:Int) {
        guard let id = current?.id, let i = queue.firstIndex(of:id) else { return }
        let next = queue[(i + delta + queue.count) % queue.count]
        if let item = entries.first(where:{$0.id == next}) { play(item) }
    }
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.player === player else { return }
            guard flag, let item = self.current else { self.stop(); return }
            if self.loop == 2 { self.play(item) }
            else if self.loop == 1 || self.queue.last != item.id { self.step(1) }
            else { self.stop() }
        }
    }
}
