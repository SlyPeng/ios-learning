import SwiftUI
import PhotosUI

struct DishDraft {
    var name = ""
    var flavor = "鲜香"
    var spice = 1
    var minutes = 20
    var ingredients = ""
    var method = ""
    var artwork = 0
    var photo: Data?

    var isValid: Bool {
        [name, flavor, ingredients, method].allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    mutating func use(_ dish: Dish) {
        name = dish.name
        flavor = dish.flavor
        spice = dish.spice
        minutes = dish.minutes
        ingredients = dish.ingredients
        method = dish.method
        artwork = dish.artwork
        photo = nil
    }

    func makeDish(position: Int) -> Dish {
        Dish(name: name.trimmingCharacters(in: .whitespacesAndNewlines), flavor: flavor.trimmingCharacters(in: .whitespacesAndNewlines), spice: spice, minutes: minutes, ingredients: ingredients, method: method, artwork: artwork, position: position, photo: photo)
    }
}

struct DishEditor: View {
    let saving: Bool
    let onCancel: () -> Void
    let onSave: (DishDraft) -> Void
    @State private var draft = DishDraft()
    @State private var photoItem: PhotosPickerItem?
    @State private var loadingPhoto = false
    @State private var photoError = false
    @FocusState private var focusedField: Field?
    private enum Field: Hashable { case name, flavor, ingredients, method }
    private let examples = Dish.examples()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 14) {
                        DishArtwork(artwork: draft.artwork, photo: draft.photo)
                            .frame(width: 180, height: 180)
                            .clipShape(.rect(cornerRadius: 28))
                            .dishFrame("composer-photo")
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label(loadingPhoto ? "正在读取照片…" : "从相册选择照片", systemImage: "photo.on.rectangle")
                        }
                        .disabled(loadingPhoto)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }

                Section("选一道菜作模板") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(examples) { dish in
                                Button { draft.use(dish) } label: {
                                    VStack(spacing: 6) {
                                        DishArtwork(artwork: dish.artwork)
                                            .frame(width: 58, height: 58)
                                            .clipShape(.circle)
                                        Text(dish.name).font(.caption2).foregroundStyle(.primary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("dish.template.\(dish.artwork)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("这道菜的个性") {
                    TextField("菜名", text: $draft.name)
                        .focused($focusedField, equals: .name)
                        .accessibilityIdentifier("dish.name")
                    TextField("味道，例如：酸甜、蒜香", text: $draft.flavor)
                        .focused($focusedField, equals: .flavor)
                    Picker("辣度", selection: $draft.spice) {
                        ForEach(Array(["不辣", "微辣", "中辣", "香辣", "很辣"].enumerated()), id: \.offset) { index, name in
                            Text(name).tag(index)
                        }
                    }
                    Stepper("制作时间：\(draft.minutes) 分钟", value: $draft.minutes, in: 5...180, step: 5)
                }

                Section("材料 · 每行一种") {
                    TextEditor(text: $draft.ingredients)
                        .focused($focusedField, equals: .ingredients)
                        .frame(minHeight: 90)
                        .accessibilityLabel("材料")
                        .accessibilityIdentifier("dish.ingredients")
                }
                Section("制作方法 · 每行一步") {
                    TextEditor(text: $draft.method)
                        .focused($focusedField, equals: .method)
                        .frame(minHeight: 130)
                        .accessibilityLabel("制作方法")
                        .accessibilityIdentifier("dish.method")
                }
                Text("填写菜名、味道、材料和做法，就可以上桌。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("添加一道菜")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        focusedField = nil
                        onCancel()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("上桌") {
                        focusedField = nil
                        onSave(draft)
                    }
                        .fontWeight(.semibold)
                        .disabled(!draft.isValid || saving || loadingPhoto)
                        .accessibilityIdentifier("dish.confirm")
                }
            }
        }
        .task(id: photoItem) {
            guard let item = photoItem else { return }
            loadingPhoto = true
            defer { loadingPhoto = false }
            do {
                guard let data = try await item.loadTransferable(type: Data.self), !Task.isCancelled,
                      let prepared = DishImages.preparedPhoto(data) else {
                    if !Task.isCancelled { photoError = true }
                    return
                }
                draft.photo = prepared
            } catch {
                if !Task.isCancelled { photoError = true }
            }
        }
        .alert("无法读取这张照片", isPresented: $photoError) {
            Button("好", role: .cancel) { }
        } message: {
            Text("请重新选择一张照片，或使用内置菜品图标。")
        }
    }
}
