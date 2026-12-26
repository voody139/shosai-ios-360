import SwiftUI

/// История: статистика и все сохранённые диалоги.
struct HistoryView: View {
    @EnvironmentObject private var store: ShosStore
    @State private var search = ""
    @State private var onlyFavorites = false

    var body: some View {
        NavigationStack {
            ZStack {
                ShosBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        stats
                        filters
                        if filtered.isEmpty {
                            empty
                        } else {
                            ForEach(filtered) { session in
                                card(session)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("История")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        store.newSession()
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(ShosPalette.text)
                    }
                }
            }
        }
    }

    private var stats: some View {
        HStack(spacing: 10) {
            statCard("Диалогов", "\(store.sessions.count)")
            statCard("Сообщений", "\(store.sessions.reduce(0) { $0 + $1.messages.count })")
            statCard("Инструментов", "\(store.sessions.reduce(0) { $0 + $1.messages.reduce(0) { $0 + $1.tools.count } })")
        }
    }

    private func statCard(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(ShosFont.bold(19))
                .foregroundStyle(ShosPalette.text)
            Text(title)
                .font(ShosFont.regular(10.5))
                .foregroundStyle(ShosPalette.textDim)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(ShosPalette.surface.opacity(0.85),
                    in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous)
            .stroke(ShosPalette.line, lineWidth: 1))
    }

    private var filters: some View {
        VStack(spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13))
                    .foregroundStyle(ShosPalette.textFaint)
                TextField("Поиск по диалогам", text: $search)
                    .font(ShosFont.regular(14))
                    .foregroundStyle(ShosPalette.text)
                    .textFieldStyle(.plain)
                    .tint(ShosPalette.text)
                if !search.isEmpty {
                    Button {
                        search = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(ShosPalette.textFaint)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(ShosPalette.surface, in: Capsule())
            .overlay(Capsule().stroke(ShosPalette.line, lineWidth: 1))

            HStack(spacing: 8) {
                chip("Все", active: !onlyFavorites) { onlyFavorites = false }
                chip("Избранное", active: onlyFavorites) { onlyFavorites = true }
                Spacer()
            }
        }
    }

    private func chip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(ShosFont.medium(12.5))
                .foregroundStyle(active ? ShosPalette.canvas : ShosPalette.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(active ? ShosPalette.text : ShosPalette.surface, in: Capsule())
                .overlay(Capsule().stroke(active ? Color.clear : ShosPalette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Image(systemName: "clock")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(ShosPalette.textFaint)
            Text("Ничего не найдено")
                .font(ShosFont.regular(14))
                .foregroundStyle(ShosPalette.textDim)
        }
        .padding(.top, 50)
    }

    private var filtered: [Session] {
        var list = store.sessions
        if onlyFavorites { list = list.filter(\.favorite) }
        if !search.isEmpty {
            let needle = search.lowercased()
            list = list.filter { session in
                session.title.lowercased().contains(needle)
                || session.messages.contains { $0.text.lowercased().contains(needle) }
            }
        }
        return list.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func card(_ session: Session) -> some View {
        Button {
            store.open(session)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(session.title)
                        .font(ShosFont.semibold(15))
                        .foregroundStyle(ShosPalette.text)
                        .lineLimit(1)
                    Spacer()
                    if session.favorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(ShosPalette.yellow)
                    }
                }
                if let preview = session.messages.last(where: { !$0.text.isEmpty })?.text {
                    Text(preview)
                        .font(ShosFont.regular(13))
                        .foregroundStyle(ShosPalette.textDim)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                HStack(spacing: 8) {
                    Text("\(session.messages.count) сообщений")
                        .font(ShosFont.regular(11))
                        .foregroundStyle(ShosPalette.textFaint)
                    Text("·")
                        .foregroundStyle(ShosPalette.textFaint)
                    Text(session.updatedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(ShosFont.regular(11))
                        .foregroundStyle(ShosPalette.textFaint)
                    Spacer()
                    Button {
                        store.toggleFavorite(session)
                    } label: {
                        Image(systemName: session.favorite ? "star.fill" : "star")
                            .font(.system(size: 13))
                            .foregroundStyle(session.favorite ? ShosPalette.yellow : ShosPalette.textFaint)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ShosPalette.surface.opacity(0.85),
                        in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(ShosPalette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
