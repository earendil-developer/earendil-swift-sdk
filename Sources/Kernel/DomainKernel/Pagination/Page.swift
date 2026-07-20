import Foundation

/// One page of a cursor-paginated collection.
///
/// A repository returning unbounded history should be paginated from day one:
///
/// ```swift
/// protocol WorkoutRepository: Sendable {
///     func page(after cursor: Cursor<Workout>?, limit: Int) async throws -> Page<Workout>
/// }
/// ```
///
/// `nextCursor` is `nil` on the last page.
public struct Page<Item: Sendable>: Sendable {

    /// The items of this page, in the order the backend returned them.
    public let items: [Item]

    /// Token to fetch the page after this one; `nil` when this is the last page.
    public let nextCursor: Cursor<Item>?

    public init(items: [Item], nextCursor: Cursor<Item>?) {
        self.items = items
        self.nextCursor = nextCursor
    }
}

extension Page: Equatable where Item: Equatable {}
extension Page: Hashable where Item: Hashable {}
extension Page: Codable where Item: Codable {}
