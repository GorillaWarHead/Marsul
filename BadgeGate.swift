import Foundation

// Badge changes have a separate path from preview parsing. Never notify
// for the first snapshot, reappearing rows, or an explicitly muted thread.
struct BadgeGate {
 private var previous:Int?
 private var known=Set<String>()
 private var prior=Set<String>()
 private var fallback:String?
 private var stamp=Date.distantPast
 mutating func observe(total:Int,loaded:Int,ids:[String],muted:Set<String>,hasEvent:Bool)->String? {
  guard loaded>0 else{return nil}
  let current=Set(ids)
  defer {previous=total;prior=current;known.formUnion(current)}
  if total==0{known.removeAll();fallback=nil}
  guard let previous,total>previous,!hasEvent else{return nil}
  let added=current.subtracting(prior)
  let fresh=added.subtracting(known).subtracting(muted)
  guard !fresh.isEmpty || (added.isEmpty && total>ids.count) else{return nil}
  let path=ids.first(where:{fresh.contains($0)}) ?? "row:inbox"
  fallback=path;stamp=Date()
  return path
 }
 mutating func markRead(_ paths:[String]){known.subtract(paths)}
 mutating func suppressesFollowUp(_ path:String)->Bool{
  guard Date().timeIntervalSince(stamp)<2.5, fallback==path || fallback=="row:inbox" else{return false}
  fallback=nil;return true
 }
}
