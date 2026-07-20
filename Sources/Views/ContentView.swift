import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = FileReviewViewModel()

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "1a1a2e"), Color(hex: "16213e")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            if viewModel.mode == nil {
                ModeSelectionView(onSelect: { mode in
                    viewModel.setMode(mode)
                })
            } else if viewModel.isLoading {
                LoadingView()
            } else if viewModel.files.isEmpty {
                EmptyStateView(
                    mode: viewModel.mode ?? .screenshots,
                    onRefresh: { viewModel.loadFiles() },
                    onBack: { viewModel.mode = nil }
                )
            } else if viewModel.remaining == 0 {
                CompletedView(
                    kept: viewModel.keptCount,
                    deleted: viewModel.deletedCount,
                    starred: viewModel.starredFiles.count,
                    onStartOver: { viewModel.mode = nil },
                    onResetHistory: {
                        viewModel.resetReviewHistory()
                        viewModel.loadFiles()
                    }
                )
            } else {
                ReviewView(viewModel: viewModel)
            }
        }
    }
}
