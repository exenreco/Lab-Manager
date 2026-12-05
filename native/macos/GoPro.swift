import Foundation
import StoreKit

private let productID = "com.exenreco.labmanager.go_pro"
private let storeBundleID = "com.exenreco.labmanager.mobile"
public typealias StoreReply = @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>) -> Void

private struct Snapshot: Encodable {
    var owned: Bool?
    var price: String?
    var status: String
    var storeAvailable = false
}

@MainActor
private func currentOwnership() async -> Bool {
    for await result in Transaction.currentEntitlements {
        if case .verified(let transaction) = result,
           transaction.productID == productID, transaction.revocationDate == nil {
            return true
        }
    }
    return false
}

@MainActor
private func finishEntitledTransactions() async {
    for await result in Transaction.unfinished {
        if case .verified(let transaction) = result,
           transaction.productID == productID, transaction.revocationDate == nil {
            await transaction.finish()
        }
    }
}

@MainActor
private func perform(_ action: UInt8) async -> Snapshot {
    guard Bundle.main.bundleIdentifier == storeBundleID else {
        return Snapshot(status: "Go Pro purchases and restores require the App Store build.")
    }

    var snapshot = Snapshot(status: "Go Pro is unavailable in this storefront.", storeAvailable: true)
    snapshot.owned = await currentOwnership()

    if action == 2 {
        do {
            try await AppStore.sync()
            snapshot.owned = await currentOwnership()
            snapshot.status = snapshot.owned == true
                ? "Go Pro restored." : "No Go Pro purchase was found for this Apple Account."
        } catch {
            snapshot.status = "Could not restore purchases. Try again."
        }
        return snapshot
    }

    if snapshot.owned == true {
        snapshot.status = "Go Pro is active."
        return snapshot
    }

    do {
        guard let product = try await Product.products(for: [productID]).first(where: {
            $0.id == productID && $0.type == .nonConsumable
        }) else { return snapshot }

        snapshot.price = product.displayPrice
        snapshot.status = "One-time purchase."
        guard action == 1 else { return snapshot }
        switch try await product.purchase() {
        case .success(.verified(let transaction)) where
             transaction.productID == productID && transaction.revocationDate == nil:
            snapshot.owned = true
            snapshot.status = "Go Pro is active."
            // Rust applies ownership before requesting acknowledgement.
        case .success:
            snapshot.status = "Purchase verification failed. Try Restore purchases."
        case .pending:
            snapshot.status = "Purchase pending. Devices unlock after approval."
        case .userCancelled:
            snapshot.status = "Purchase canceled."
        @unknown default:
            snapshot.status = "The purchase could not complete. Try again."
        }
    } catch {
        snapshot.status = action == 1 ? "The purchase could not complete. Try again."
            : "Could not connect to the App Store. Try again."
    }
    return snapshot
}

@_cdecl("lab_manager_finish_go_pro")
public func labManagerFinishGoPro() {
    Task { @MainActor in
        await finishEntitledTransactions()
    }
}

@_cdecl("lab_manager_go_pro")
public func labManagerGoPro(_ action: UInt8, _ context: UnsafeMutableRawPointer?, _ reply: StoreReply) {
    let address = context.map { UInt(bitPattern: $0) }
    Task { @MainActor in
        let snapshot = await perform(action)
        let json = (try? JSONEncoder().encode(snapshot)).map {
            String(decoding: $0, as: UTF8.self)
        } ?? "{}"
        json.withCString { reply(address.flatMap { UnsafeMutableRawPointer(bitPattern: $0) }, $0) }
    }
}
