import SwiftUI
import UIKit

/// The profile photo as a circle, or the first letter of the name until one is chosen.
struct AvatarView: View {
    var data: Data?
    var name: String
    var size: CGFloat = 120

    var body: some View {
        Group {
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    Theme.moss.opacity(0.16)
                    if let first = name.trimmingCharacters(in: .whitespaces).first {
                        Text(String(first).uppercased())
                            .font(.system(size: size * 0.42, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.moss)
                    } else {
                        Image(systemName: "person.fill")
                            .font(.system(size: size * 0.4))
                            .foregroundStyle(Theme.moss)
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
        .accessibilityLabel("Profile photo")
    }
}

/// The profile photo is also kept in its own file, written the moment it changes, so a sync with an older
/// cloud copy (which has no photo) can never wipe it.
enum AvatarStore {
    private static var file: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("Dayforge", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("avatar.jpg")
    }

    static func save(_ data: Data?) {
        guard let file else { return }
        if let data { try? data.write(to: file, options: .atomic) } else { try? FileManager.default.removeItem(at: file) }
    }

    static func load() -> Data? {
        guard let file else { return nil }
        return try? Data(contentsOf: file)
    }
}

enum AvatarImage {
    /// Shrinks a picked photo to a square-ish 400 px JPEG so it syncs quickly.
    static func prepare(_ raw: Data) -> Data? {
        guard let image = UIImage(data: raw) else { return nil }
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, 400 / longest)
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: target).image { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
        return resized.jpegData(compressionQuality: 0.8)
    }
}

/// The profile photo as a round tab-bar icon. Tab bars tint template images a single colour, so
/// this is drawn as an original-colour image, with a ring in the theme colour while selected.
enum TabBarAvatar {
    private static var cache: [Int: UIImage] = [:]

    static func image(from data: Data?, selected: Bool, ring: Color) -> UIImage? {
        guard let data, let photo = UIImage(data: data) else { return nil }
        var hasher = Hasher()
        hasher.combine(data)
        hasher.combine(selected)
        hasher.combine(ring.description)
        let key = hasher.finalize()
        if let cached = cache[key] { return cached }

        let size = CGSize(width: 28, height: 28)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            let bounds = CGRect(origin: .zero, size: size)
            if selected {
                UIColor(ring).setFill()
                UIBezierPath(ovalIn: bounds).fill()
            } else {
                UIColor.systemGray3.setFill()
                UIBezierPath(ovalIn: bounds).fill()
            }
            let photoRect = bounds.insetBy(dx: selected ? 2.5 : 1, dy: selected ? 2.5 : 1)
            UIBezierPath(ovalIn: photoRect).addClip()
            let scale = max(photoRect.width / photo.size.width, photoRect.height / photo.size.height)
            let drawn = CGSize(width: photo.size.width * scale, height: photo.size.height * scale)
            photo.draw(in: CGRect(x: photoRect.midX - drawn.width / 2, y: photoRect.midY - drawn.height / 2,
                                  width: drawn.width, height: drawn.height))
        }.withRenderingMode(.alwaysOriginal)
        if cache.count > 8 { cache.removeAll() }
        cache[key] = image
        return image
    }
}
