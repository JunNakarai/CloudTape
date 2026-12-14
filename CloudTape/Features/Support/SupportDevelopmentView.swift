import StoreKit
import SwiftUI

struct SupportDevelopmentView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: SupportDevelopmentStore

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(String(localized: "☕ Buy Me a Coffee"))
                            .font(.headline)

                        Text(String(localized: "Help support the development of CloudTape."))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)

                    if store.isLoading {
                        HStack {
                            ProgressView()
                            Text(String(localized: "Checking price"))
                                .foregroundStyle(.secondary)
                        }
                    } else if let product = store.product {
                        Button {
                            Task {
                                await store.purchaseCoffeeSupport()
                            }
                        } label: {
                            HStack {
                                Text(product.displayPrice)
                                Spacer()
                                Text(String(localized: "Support"))
                            }
                        }
                        .disabled(store.isPurchasing)
                    } else {
                        Button {
                            Task {
                                await store.loadProduct()
                            }
                        } label: {
                            Text(String(localized: "Try Again"))
                        }
                    }

                    if store.isPurchasing {
                        HStack {
                            ProgressView()
                            Text(String(localized: "Processing purchase"))
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let errorMessage = store.errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    if let statusMessage = store.statusMessage {
                        Text(statusMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text(String(localized: "This optional purchase does not unlock extra features. All core features remain available to everyone."))
                }
            }
            .navigationTitle(String(localized: "Leave a Tip"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "Done")) {
                        dismiss()
                    }
                }
            }
            .task {
                await store.loadProduct()
            }
            .alert("CloudTape", isPresented: Binding(
                get: { store.message != nil },
                set: { if !$0 { store.message = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(store.message ?? "")
            }
        }
    }
}
