import SwiftUI
import SwiftData

// MARK: - Snippet Model

@Model
final class Snippet {
    @Attribute(.unique) var id: UUID
    var trigger: String  // The short text that triggers the snippet (e.g., "lfg")
    var content: String  // The full expansion
    var name: String     // Human-readable name
    var category: String?
    var usageCount: Int
    var createdAt: Date
    var updatedAt: Date

    init(
        trigger: String,
        content: String,
        name: String,
        category: String? = nil
    ) {
        self.id = UUID()
        self.trigger = trigger.lowercased()
        self.content = content
        self.name = name
        self.category = category
        self.usageCount = 0
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    func incrementUsage() {
        usageCount += 1
        updatedAt = Date()
    }
}

// MARK: - Session History Model

@Model
final class SessionHistory {
    @Attribute(.unique) var id: UUID
    var command: String
    var timestamp: Date
    var wasSnippet: Bool

    init(command: String, wasSnippet: Bool = false) {
        self.id = UUID()
        self.command = command
        self.timestamp = Date()
        self.wasSnippet = wasSnippet
    }
}

// MARK: - Snippet Manager

@Observable
@MainActor
final class SnippetManager {
    private var modelContext: ModelContext?

    var currentQuery: String = ""
    var suggestions: [Snippet] = []
    var showSuggestions: Bool = false

    private let maxSuggestions = 5
    private let minQueryLength = 2

    func configure(modelContext: ModelContext) {
        self.modelContext = modelContext
        loadDefaultSnippetsIfNeeded()
    }

    // MARK: - Query Handling

    /// Called on every character typed to check for snippet matches
    func updateQuery(_ text: String) {
        // Extract the last "word" being typed
        let words = text.components(separatedBy: .whitespaces)
        guard let lastWord = words.last, lastWord.count >= minQueryLength else {
            clearSuggestions()
            return
        }

        currentQuery = lastWord.lowercased()
        fetchSuggestions(for: currentQuery)
    }

    func clearSuggestions() {
        currentQuery = ""
        suggestions = []
        showSuggestions = false
    }

    // MARK: - Snippet Operations

    func expandSnippet(_ snippet: Snippet) -> String {
        snippet.incrementUsage()
        try? modelContext?.save()
        clearSuggestions()
        return snippet.content
    }

    func createSnippet(trigger: String, content: String, name: String, category: String? = nil) throws {
        guard let context = modelContext else { return }

        // Validate trigger doesn't already exist
        let lowercasedTrigger = trigger.lowercased()
        let existingDescriptor = FetchDescriptor<Snippet>(
            predicate: #Predicate { $0.trigger == lowercasedTrigger }
        )
        let existing = try context.fetch(existingDescriptor)

        guard existing.isEmpty else {
            throw SnippetError.triggerAlreadyExists
        }

        let snippet = Snippet(
            trigger: trigger,
            content: content,
            name: name,
            category: category
        )
        context.insert(snippet)
        try context.save()
    }

    func deleteSnippet(_ snippet: Snippet) {
        modelContext?.delete(snippet)
        try? modelContext?.save()
    }

    func updateSnippet(_ snippet: Snippet, trigger: String?, content: String?, name: String?) {
        if let trigger = trigger {
            snippet.trigger = trigger.lowercased()
        }
        if let content = content {
            snippet.content = content
        }
        if let name = name {
            snippet.name = name
        }
        snippet.updatedAt = Date()
        try? modelContext?.save()
    }

    func getAllSnippets() -> [Snippet] {
        guard let context = modelContext else { return [] }

        let descriptor = FetchDescriptor<Snippet>(
            sortBy: [SortDescriptor(\.usageCount, order: .reverse)]
        )

        return (try? context.fetch(descriptor)) ?? []
    }

    // MARK: - Private Methods

    private func fetchSuggestions(for query: String) {
        guard let context = modelContext else { return }

        // Fetch snippets where trigger starts with query
        let descriptor = FetchDescriptor<Snippet>(
            predicate: #Predicate { snippet in
                snippet.trigger.localizedStandardContains(query)
            },
            sortBy: [SortDescriptor(\.usageCount, order: .reverse)]
        )

        do {
            let results = try context.fetch(descriptor)
            suggestions = Array(results.prefix(maxSuggestions))
            showSuggestions = !suggestions.isEmpty
        } catch {
            suggestions = []
            showSuggestions = false
        }
    }

    private func loadDefaultSnippetsIfNeeded() {
        guard let context = modelContext else { return }

        // Check if we already have snippets
        let countDescriptor = FetchDescriptor<Snippet>()
        let count = (try? context.fetchCount(countDescriptor)) ?? 0

        guard count == 0 else { return }

        // Add default snippets
        let defaults: [(trigger: String, content: String, name: String, category: String)] = [
            ("gs", "git status", "Git Status", "Git"),
            ("gp", "git push", "Git Push", "Git"),
            ("gl", "git pull", "Git Pull", "Git"),
            ("gc", "git commit -m \"\"", "Git Commit", "Git"),
            ("gco", "git checkout ", "Git Checkout", "Git"),
            ("gb", "git branch", "Git Branch", "Git"),
            ("gd", "git diff", "Git Diff", "Git"),
            ("glog", "git log --oneline -20", "Git Log", "Git"),

            ("ll", "ls -la", "List All", "Files"),
            ("la", "ls -la", "List All", "Files"),
            ("mkd", "mkdir -p ", "Make Directory", "Files"),
            ("rmrf", "rm -rf ", "Remove Recursive", "Files"),

            ("dc", "docker compose", "Docker Compose", "Docker"),
            ("dcu", "docker compose up -d", "Docker Up", "Docker"),
            ("dcd", "docker compose down", "Docker Down", "Docker"),
            ("dps", "docker ps", "Docker PS", "Docker"),

            ("py", "python3 ", "Python", "Dev"),
            ("nrd", "npm run dev", "NPM Dev", "Dev"),
            ("nrb", "npm run build", "NPM Build", "Dev"),
            ("nrt", "npm run test", "NPM Test", "Dev"),

            ("cls", "clear", "Clear Screen", "Util"),
            ("hg", "history | grep ", "History Grep", "Util"),
            ("ports", "netstat -tulpn", "Show Ports", "Util"),
        ]

        for (trigger, content, name, category) in defaults {
            let snippet = Snippet(
                trigger: trigger,
                content: content,
                name: name,
                category: category
            )
            context.insert(snippet)
        }

        try? context.save()
    }
}

// MARK: - Errors

enum SnippetError: Error, LocalizedError {
    case triggerAlreadyExists
    case invalidTrigger
    case invalidContent

    var errorDescription: String? {
        switch self {
        case .triggerAlreadyExists:
            return "A snippet with this trigger already exists"
        case .invalidTrigger:
            return "Invalid trigger text"
        case .invalidContent:
            return "Snippet content cannot be empty"
        }
    }
}

// MARK: - Snippet Suggestion View

struct SnippetSuggestionOverlay: View {
    let snippets: [Snippet]
    let query: String
    let onSelect: (Snippet) -> Void
    let onDismiss: () -> Void

    @State private var selectedIndex: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Image(systemName: "command")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(GlassDesign.Colors.terminalGreen)

                Text("Snippets")
                    .font(GlassDesign.Fonts.caption)
                    .foregroundStyle(GlassDesign.Colors.textSecondary)

                Spacer()

                Text("matching \"\(query)\"")
                    .font(GlassDesign.Fonts.caption)
                    .foregroundStyle(GlassDesign.Colors.textTertiary)

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(GlassDesign.Colors.textTertiary)
                }
            }
            .padding(.horizontal, GlassDesign.Spacing.sm)
            .padding(.vertical, GlassDesign.Spacing.xs)

            Divider()
                .background(GlassDesign.Colors.glassBorder)

            // Suggestions list
            ForEach(Array(snippets.enumerated()), id: \.element.id) { index, snippet in
                SnippetSuggestionRow(
                    snippet: snippet,
                    isSelected: index == selectedIndex,
                    onTap: { onSelect(snippet) }
                )
            }
        }
        .frame(maxWidth: 320)
        .glassMaterial(intensity: .prominent, cornerRadius: GlassDesign.Radii.medium)
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
    }
}

struct SnippetSuggestionRow: View {
    let snippet: Snippet
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: GlassDesign.Spacing.sm) {
                // Trigger badge
                Text(snippet.trigger)
                    .font(GlassDesign.Fonts.terminalSmall)
                    .foregroundStyle(GlassDesign.Colors.terminalGreen)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(GlassDesign.Colors.terminalGreen.opacity(0.15))
                    }

                // Name and content preview
                VStack(alignment: .leading, spacing: 2) {
                    Text(snippet.name)
                        .font(GlassDesign.Fonts.displaySmall)
                        .foregroundStyle(GlassDesign.Colors.textPrimary)
                        .lineLimit(1)

                    Text(snippet.content)
                        .font(GlassDesign.Fonts.terminalSmall)
                        .foregroundStyle(GlassDesign.Colors.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                // Usage count
                if snippet.usageCount > 0 {
                    Text("\(snippet.usageCount)")
                        .font(GlassDesign.Fonts.caption)
                        .foregroundStyle(GlassDesign.Colors.textTertiary)
                }
            }
            .padding(.horizontal, GlassDesign.Spacing.sm)
            .padding(.vertical, GlassDesign.Spacing.xs)
            .background {
                if isSelected {
                    Rectangle()
                        .fill(GlassDesign.Colors.glassTint)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Snippet Management Sheet

struct SnippetManagementSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Snippet.usageCount, order: .reverse) private var snippets: [Snippet]

    @State private var showCreateSheet = false
    @State private var searchText = ""

    var filteredSnippets: [Snippet] {
        if searchText.isEmpty {
            return snippets
        }
        return snippets.filter {
            $0.trigger.localizedCaseInsensitiveContains(searchText) ||
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.content.localizedCaseInsensitiveContains(searchText)
        }
    }

    var groupedSnippets: [String: [Snippet]] {
        Dictionary(grouping: filteredSnippets) { $0.category ?? "Uncategorized" }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(groupedSnippets.keys.sorted(), id: \.self) { category in
                    Section(category) {
                        ForEach(groupedSnippets[category] ?? []) { snippet in
                            SnippetRow(snippet: snippet)
                        }
                        .onDelete { indexSet in
                            deleteSnippets(in: category, at: indexSet)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search snippets")
            .navigationTitle("Snippets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showCreateSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showCreateSheet) {
                CreateSnippetSheet()
            }
        }
    }

    private func deleteSnippets(in category: String, at offsets: IndexSet) {
        guard let categorySnippets = groupedSnippets[category] else { return }
        for index in offsets {
            modelContext.delete(categorySnippets[index])
        }
    }
}

struct SnippetRow: View {
    let snippet: Snippet

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(snippet.trigger)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.green)

                Spacer()

                Text(snippet.name)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Text(snippet.content)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
    }
}

struct CreateSnippetSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var trigger = ""
    @State private var content = ""
    @State private var name = ""
    @State private var category = ""
    @State private var showError = false
    @State private var errorMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Trigger") {
                    TextField("Short text (e.g., 'gs')", text: $trigger)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("Expansion") {
                    TextField("Full command", text: $content, axis: .vertical)
                        .lineLimit(3...6)
                        .autocorrectionDisabled()
                }

                Section("Details") {
                    TextField("Name", text: $name)
                    TextField("Category (optional)", text: $category)
                }
            }
            .navigationTitle("New Snippet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { saveSnippet() }
                        .disabled(trigger.isEmpty || content.isEmpty || name.isEmpty)
                }
            }
            .alert("Error", isPresented: $showError) {
                Button("OK") {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func saveSnippet() {
        let snippet = Snippet(
            trigger: trigger,
            content: content,
            name: name,
            category: category.isEmpty ? nil : category
        )
        modelContext.insert(snippet)

        do {
            try modelContext.save()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
