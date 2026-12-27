import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

struct Shelf: View {
    @ObservedObject var lib: Library
    var open: (URL) -> Void
    @State private var scope = 0
    @State private var query = ""
    @State private var link = ""
    @State private var importing = false
    @State private var asking = false
    @State private var pending: Entry?
    @State private var listName = ""
    @State private var draft = ""
    @State private var creating = false
    @State private var selectedID: UUID?
    var lists: [String] { Array(Set(lib.entries.flatMap { $0.lists ?? [] })).sorted() }
    func membership(_ id:UUID, _ name:String) {
        guard let i = lib.entries.firstIndex(where:{$0.id == id}) else { return }
        var names = lib.entries[i].lists ?? []
        if names.contains(name) { names.removeAll { $0 == name } } else { names.append(name) }
        lib.entries[i].lists = names
        if !lists.contains(listName) { listName = "" }
    }
    var visible: [Entry] {
        lib.entries.filter {
            (listName.isEmpty || ($0.lists ?? []).contains(listName)) &&
            (scope == 0 || (scope == 1 && $0.file != nil) || (scope == 2 && $0.heart) || (scope == 3 && $0.link != nil)) &&
            (query.isEmpty || $0.title.localizedCaseInsensitiveContains(query))
        }
    }
    var body: some View {
        VStack(spacing:8) {
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("Kitabxanada axtar",text:$query)
                if !query.isEmpty { Button { query = "" } label: { Image(systemName:"xmark.circle.fill") } }
                Menu {
                    Button("Files-dan əlavə et",systemImage:"folder") { importing = true }
                    Button("Linkdən endir",systemImage:"arrow.down.circle") { asking = true }.disabled(lib.busy)
                } label: { Image(systemName:"plus.circle.fill").font(.title).frame(width:44,height:44) }
            }
            Picker("Göstər",selection:$scope) {
                Text("Hamısı").tag(0)
                Text("Oflayn").tag(1)
                Text("Sevimli").tag(2)
                Text("Keçidlər").tag(3)
            }.pickerStyle(.segmented)
            HStack(spacing:16) {
                Menu {
                    Button("Bütün siyahılar") { listName = "" }
                    ForEach(lists,id: \.self) { name in Button(name) { listName = name } }
                } label: { Label(listName.isEmpty ? "Pleylistlər" : listName,systemImage:"music.note.list").lineLimit(1) }
                Spacer()
                Button { lib.shuffle.toggle(); lib.reorder(lib.current?.id) } label: {
                    Image(systemName:"shuffle").foregroundStyle(lib.shuffle ? Color.mint : Color.secondary)
                }.accessibilityLabel("Qarışıq oxut")
                Button { lib.loop = (lib.loop + 1) % 3 } label: {
                    Image(systemName:lib.loop == 2 ? "repeat.1" : "repeat").foregroundStyle(lib.loop == 0 ? Color.secondary : Color.mint)
                }.accessibilityLabel("Təkrar")
                Menu {
                    ForEach([5,15,30,45,60],id: \.self) { m in Button(String(m) + " dəq") { lib.sleepAfter(m) } }
                    Button("Söndür") { lib.sleepAfter(0) }
                } label: {
                    if let end = lib.deadline { Text(end,style:.timer).monospacedDigit().fixedSize() }
                    else { Image(systemName:"moon.zzz") }
                }
            }.frame(minHeight:36)
            if lib.busy {
                HStack { ProgressView(); Text("Endirilir…"); Spacer(); Button("Ləğv et") { lib.download?.cancel() } }
            }
            if visible.isEmpty {
                ContentUnavailableView("Siyahı boşdur",systemImage:"music.note.list",
                  description:Text("Audio üçün + düyməsinə toxun. YouTube və Music-də keçidi saxlamaq üçün əlfəcinə toxun."))
            } else {
                List(visible) { item in
                    HStack {
                        Button {
                            if let url = item.link { open(url) }
                            else {
                                lib.start(item,in:visible)
                            }
                        } label: {
                            HStack {
                                Image(systemName:item.file == nil ? "link" : (lib.current?.id == item.id ? "waveform" : "play.circle.fill"))
                                    .font(.title2).frame(width:34)
                                VStack(alignment:.leading) {
                                    Text(item.title).foregroundStyle(.primary).lineLimit(2)
                                    Text(item.link?.host ?? "Oflayn").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Menu {
                            Button("Yeni pleylist") { selectedID = item.id; draft = ""; creating = true }
                            ForEach(lists,id: \.self) { name in
                                Button { membership(item.id,name) } label: {
                                    Label(name,systemImage:(item.lists ?? []).contains(name) ? "checkmark" : "plus")
                                }
                            }
                        } label: { Image(systemName:"ellipsis.circle").frame(width:32,height:44) }.buttonStyle(.borderless)
                        Button {
                            if let i = lib.entries.firstIndex(where:{$0.id == item.id}) { lib.entries[i].heart.toggle() }
                        } label: { Image(systemName:item.heart ? "heart.fill" : "heart").frame(width:40,height:44) }
                        .buttonStyle(.borderless).accessibilityLabel("Sevimlilər")
                    }.swipeActions {
                        Button("Sil",role:.destructive) { pending = item }
                    }
                }.listStyle(.plain)
            }
            if let item = lib.current {
                HStack {
                    if let art = lib.cover {
                        Image(uiImage:art).resizable().scaledToFill().frame(width:44,height:44).clipShape(RoundedRectangle(cornerRadius:7))
                    } else { Image(systemName:"music.note").frame(width:36,height:40) }
                    Text(item.title).lineLimit(2).font(.subheadline.bold())
                    Spacer()
                    Button { lib.step(-1) } label: { Image(systemName:"backward.fill") }
                    Button { lib.toggle() } label: { Image(systemName:lib.playing ? "pause.circle.fill" : "play.circle.fill").font(.largeTitle) }
                    Button { lib.step(1) } label: { Image(systemName:"forward.fill") }
                }.padding().background(.mint.opacity(0.14),in:RoundedRectangle(cornerRadius:18))
                TimelineView(.periodic(from:.now,by:1)) { _ in
                    ProgressView(value:lib.player?.currentTime ?? 0,total:max(1,lib.player?.duration ?? 1))
                }
            }
        }.padding(.horizontal).tint(.mint)
        .fileImporter(isPresented:$importing,allowedContentTypes:[.audio],allowsMultipleSelection:true) { result in
            do {
                let urls = try result.get()
                for url in urls {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    do { try lib.store(url,name:url.lastPathComponent) }
                    catch { lib.message = "Əlavə edilmədi — " + url.lastPathComponent }
                }
            } catch { lib.message = "Fayl seçilmədi" }
        }
        .alert("Audio endir",isPresented:$asking) {
            TextField("https://…/mahnı.mp3",text:$link).keyboardType(.URL).textInputAutocapitalization(.never)
            Button("Endir") { lib.fetch(link); link = "" }
            Button("Ləğv et",role:.cancel) { link = "" }
        } message: { Text("Yalnız endirməyə icazən olan birbaşa audio linki. Maksimum 150 MB. YouTube keçidləri burada işləmir.") }
        .alert("Yeni pleylist",isPresented:$creating) {
            TextField("Ad",text:$draft)
            Button("Yarat") {
                let name = draft.trimmingCharacters(in:.whitespacesAndNewlines)
                if let id = selectedID, !name.isEmpty, !lists.contains(name) { membership(id,name) }
                else { lib.message = "Fərqli ad seç" }
            }
            Button("Ləğv et",role:.cancel) {}
        }
        .onChange(of:lists) { _, names in if !names.contains(listName) { listName = "" } }
        .confirmationDialog("Kitabxanadan silinsin?",isPresented:Binding(get:{pending != nil},set:{if !$0 {pending = nil}}),titleVisibility:.visible,presenting:pending) { item in
            Button("Sil",role:.destructive) { lib.erase(item) }
        }
    }
}
