import SwiftUI
import UIKit

struct Release: Decodable, Identifiable {
  struct Change: Decodable {
    let kind: String
    let text: Translation
  }
  let version: String
  let build: Int
  let title: Translation
  let changes: [Change]
  var id: Int { build }

  static let history: [Release] = {
    guard let url = Resources.file("releases.json"), let data = try? Data(contentsOf: url),
      let releases = try? JSONDecoder().decode([Release].self, from: data)
    else { return [] }
    return releases
  }()
  static let versionName =
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
  static let buildNumber =
    Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "–"
  var current: Bool { version == Self.versionName && String(build) == Self.buildNumber }
  func matches(_ query: String) -> Bool {
    let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return term.isEmpty || version.contains(term) || String(build) == term
      || title.values.contains { $0.localizedStandardContains(term) }
      || changes.contains { $0.text.values.contains { $0.localizedStandardContains(term) } }
  }
}

struct AboutButton: View {
  @EnvironmentObject private var studio: Studio
  @State private var presented = false
  var body: some View {
    Button {
      presented = true
    } label: {
      HStack(spacing: 10) {
        Image(systemName: "info.circle").font(.title3)
        VStack(alignment: .leading, spacing: 4) {
          Text(studio.menuCopy.wording("关于 Tatata", "About Tatata", "Informazioni su Tatata")).font(
            .headline)
          Text(studio.menuCopy.wording("更新日志", "Release notes", "Novità")).font(.caption).opacity(0.72)
        }
        Spacer(minLength: 0)
        Text(Release.versionName).font(.subheadline.monospacedDigit())
        Image(systemName: "chevron.right").font(.caption.bold())
      }.frame(minHeight: 46).contentShape(Rectangle())
    }
    .sheet(isPresented: $presented) {
      AboutPage().environmentObject(studio)
    }
  }
}

struct AboutPage: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @State private var query = ""
  @Environment(\.verticalSizeClass) private var verticalSize
  @State private var expanded = Set(Release.history.filter(\.current).map(\.build))

  private var heading: some View {
    HStack(spacing: 0) {
      Image(uiImage: Resources.image("tatata.png", 760)).renderingMode(.template)
        .resizable().scaledToFit().frame(maxWidth: 122)
        .accessibilityLabel("Tatata")
      Spacer(minLength: 8)
      LanguageStrip()
      Button {
        dismiss()
      } label: {
        Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44)
      }.accessibilityLabel(studio.t("close")).keyboardShortcut(.cancelAction)
    }.padding(.trailing, -10)
  }
  private var search: some View {
    let hint = studio.wording("搜索版本或功能", "Search versions or features", "Cerca versione o funzione")
    return HStack(spacing: 9) {
      Image(systemName: "magnifyingglass").accessibilityHidden(true)
      TextField("", text: $query).textFieldStyle(.plain)
        .overlay(alignment: .leading) {
          if query.isEmpty {
            Text(hint).translating(studio.letterPhase).lineLimit(1).minimumScaleFactor(0.7)
              .opacity(0.54).allowsHitTesting(false).accessibilityHidden(true)
          }
        }.accessibilityLabel(hint)
        .autocorrectionDisabled().textInputAutocapitalization(.never).submitLabel(.search)
      if !query.isEmpty {
        Button {
          query = ""
        } label: {
          Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
        }.padding(.trailing, -12).accessibilityLabel(
          studio.wording("清空搜索", "Clear search", "Cancella ricerca"))
      }
    }.font(.subheadline).padding(.horizontal, 15).frame(minHeight: 44)
      .background(Tone.ink.opacity(0.055), in: Capsule())
  }
  private func changeGroup(_ kind: String, _ items: [Release.Change]) -> some View {
    let added = kind == "new"
    let fixed = kind == "fixed"
    let label =
      added
      ? studio.wording("新增", "New", "Novità")
      : fixed
        ? studio.wording("修复", "Fixed", "Correzioni")
        : studio.wording("优化", "Improved", "Migliorie")
    return VStack(alignment: .leading, spacing: 6) {
      Label {
        Text(label).translating(studio.letterPhase)
      } icon: {
        Image(systemName: added ? "plus" : (fixed ? "checkmark" : "slider.horizontal.3"))
      }
        .font(.caption.bold()).padding(.horizontal, 9).padding(.vertical, 4)
        .background(
          added ? Tone.gold.opacity(0.75) : Tone.ink.opacity(fixed ? 0.13 : 0.065), in: Capsule())
      ForEach(items.indices, id: \.self) { i in
        HStack(alignment: .firstTextBaseline, spacing: 7) {
          if items.count > 1 { Text("•").accessibilityHidden(true) }
          Text(studio.text(items[i].text)).translating(studio.letterPhase).lineSpacing(4).fixedSize(
            horizontal: false, vertical: true)
        }.font(.subheadline)
      }
    }
  }
  private func entry(_ release: Release) -> some View {
    let open = expanded.contains(release.id)
    return VStack(alignment: .leading, spacing: 0) {
      Button {
        withAnimation(reduce ? nil : .smooth(duration: 0.3)) {
          if open { expanded.remove(release.id) } else { expanded.insert(release.id) }
        }
      } label: {
        HStack(spacing: 12) {
          VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
              Text(release.version).font(.headline.monospacedDigit())
              if release.current {
                Text(studio.wording("当前版本", "Current", "Attuale")).translating(studio.letterPhase)
                  .font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 3)
                  .background(Tone.gold, in: Capsule())
              }
            }
            Text(studio.text(release.title)).translating(studio.letterPhase).font(.subheadline).multilineTextAlignment(.leading)
              .opacity(0.78).fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 0)
          Image(systemName: "chevron.down").font(.subheadline.weight(.semibold)).padding(
            .horizontal, 10
          )
          .rotationEffect(.degrees(open ? 180 : 0))
        }.padding(.vertical, 15).contentShape(Rectangle())
      }.accessibilityValue(
        open
          ? studio.wording("已展开", "Expanded", "Aperto")
          : studio.wording("已收起", "Collapsed", "Chiuso"))
      if open {
        VStack(alignment: .leading, spacing: 15) {
          ForEach(["new", "improved", "fixed"], id: \.self) { kind in
            let items = release.changes.filter { $0.kind == kind }
            if !items.isEmpty { changeGroup(kind, items) }
          }
        }.padding(.bottom, 20).transition(.opacity)
      }
      Divider()
    }
  }

  var body: some View {
    let results = Release.history.filter { $0.matches(query) }
    VStack(alignment: .leading, spacing: 10) {
      heading
      #if targetEnvironment(macCatalyst)
      DeskButton()
      #endif
      if verticalSize != .compact {
        Text(
          studio.wording("版本", "Version", "Versione")
            + " \(Release.versionName) (\(Release.buildNumber))  ·  \(studio.plants.count) "
            + studio.wording("款作品", "works", "opere")
        )
        .translating(studio.letterPhase).font(.subheadline).opacity(0.75)
        Text(studio.wording("更新日志", "Release notes", "Novità")).translating(studio.letterPhase).font(Tone.title(28))
          .padding(.top, 6).accessibilityAddTraits(.isHeader)
      }
      search
      PageScroll {
        LazyVStack(alignment: .leading, spacing: 0) {
          if verticalSize == .compact {
            Text("Tatata  ·  \(Release.versionName) (\(Release.buildNumber))").font(.subheadline)
              .padding(.top, 8)
          }
          if results.isEmpty {
            Text(studio.wording("未找到相关更新", "No matching releases", "Nessuna versione trovata")).translating(studio.letterPhase)
              .padding(.vertical, 32)
          }
          ForEach(results) { release in entry(release) }
        }.padding(.bottom, 25)
      }.id(query).scrollDismissesKeyboard(.interactively).scrollIndicators(.hidden)
    }
    .padding(.horizontal, 22).padding(.top, 18)
    .frame(maxWidth: 680, maxHeight: .infinity)
    .frame(maxWidth: .infinity)
    .background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).tint(Tone.ink)
    .buttonStyle(TouchStyle()).environment(\.colorScheme, .light)
    .accessibilityAction(.escape) { dismiss() }
  }
}
