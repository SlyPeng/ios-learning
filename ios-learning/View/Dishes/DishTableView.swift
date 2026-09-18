import SwiftUI
import SwiftData

private struct DishFlight: Identifiable {
    let id = UUID()
    let dish: Dish
    let end: CGRect
}

struct DishTableView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Dish.position) private var dishes: [Dish]
    @State private var canvas = DishCanvasControl()
    @State private var showEditor = false
    @State private var serving = false
    @State private var arrivalID: UUID?
    @State private var flight: DishFlight?
    @State private var flightProgress: CGFloat = 0
    @State private var errorMessage: String?
    @State private var confirmation = 0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            DishConstellation(dishes: dishes, hidden: arrivalID, control: canvas, reduceMotion: reduceMotion)
                .ignoresSafeArea(.container)
            Button {
                showEditor = true
            } label: {
                Image(systemName: "plus").font(.title3.weight(.semibold))
                    .frame(width: 48, height: 48)
                    .modifier(DishGlassButton())
            }
            .padding(22)
            .accessibilityLabel("添加菜品")
            .accessibilityIdentifier("dishes.add")
        }
        .ignoresSafeArea(.keyboard)
        .background(tableColor.ignoresSafeArea())
        .toolbarBackground(.hidden, for: .tabBar)
        .tint(Color(red: 0.65, green: 0.28, blue: 0.13))
        .task { seedIfNeeded() }
        .sensoryFeedback(.success, trigger: confirmation)
        .sheet(isPresented: $showEditor, onDismiss: clearEditor) {
            editorOverlay
        }
        .alert("暂时无法保存", isPresented: Binding(get: { errorMessage != nil && !showEditor }, set: { if !$0 { errorMessage = nil } })) {
            Button("好", role: .cancel) { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
    }

    private var editorOverlay: some View {
        GeometryReader { geometry in
            DishEditor(saving: serving, onCancel: { showEditor = false }) { draft in
                save(draft)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .modifier(DishCondensation(progress: flight == nil ? 0 : flightProgress, size: geometry.size,
                                       origin: geometry.frame(in: .global).origin,
                                       destination: flight?.end, dish: flight?.dish,
                                       reduceMotion: reduceMotion))
            .opacity(serving && flight == nil ? 0 : 1)
            .allowsHitTesting(!serving)
        }
        .ignoresSafeArea(.keyboard)
        .presentationDetents([.large])
        .presentationDragIndicator(serving ? .hidden : .visible)
        .presentationBackground(.clear)
        .interactiveDismissDisabled(serving)
        .task(id: flight?.id) {
            DishServingFeedback.shared.prepare()
            guard let flight else { return }
            await Task.yield()
            guard self.flight?.id == flight.id else { return }
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .easeInOut(duration: 0.72), completionCriteria: .removed) {
                flightProgress = 1
            } completion: {
                guard self.flight?.id == flight.id else { return }
                finishServing()
            }
        }
        .alert("暂时无法保存", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("好", role: .cancel) { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
    }

    private var tableColor: Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.14, green: 0.13, blue: 0.11, alpha: 1)
                : UIColor(red: 0.96, green: 0.94, blue: 0.90, alpha: 1)
        })
    }
    private func startFlight(_ next: DishFlight) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            flightProgress = 0
            flight = next
        }
    }

    private func save(_ draft: DishDraft) {
        guard draft.isValid, !serving else { return }
        let dish = draft.makeDish(position: (dishes.map(\.position).max() ?? -1) + 1)
        context.insert(dish)
        do {
            try context.save()
        } catch {
            context.delete(dish)
            errorMessage = "菜品没有保存成功，请稍后重试。"
            return
        }
        arrivalID = dish.id
        let all = (dishes.filter { $0.id != dish.id } + [dish]).sorted { $0.position < $1.position }
        guard let end = canvas.prepareArrival(dish, dishes: all) else {
            showEditor = false
            arrivalID = nil
            confirmation += 1
            DishServingFeedback.shared.play()
            return
        }
        serving = true
        startFlight(DishFlight(dish: dish, end: end))
    }

    private func finishServing() {
        if let arrivalID { canvas.view?.celebrateArrival(arrivalID) }
        DishServingFeedback.shared.play()
        // Hand the image back to the table before UIKit restores the presenting page's scale.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            arrivalID = nil
            flight = nil
        }
        showEditor = false
        confirmation += 1
    }

    private func clearEditor() {
        if let id = canvas.view?.arrivalFocusID {
            canvas.view?.focus(id, animated: false)
            canvas.view?.arrivalFocusID = nil
        }
        flight = nil
        serving = false
        arrivalID = nil
    }

    private func seedIfNeeded() {
        guard dishes.isEmpty else { return }
        let examples = Dish.examples()
        examples.forEach { context.insert($0) }
        do { try context.save() } catch {
            examples.forEach { context.delete($0) }
            errorMessage = "初始菜品未能保存，请重新打开餐桌重试。"
        }
    }

}
