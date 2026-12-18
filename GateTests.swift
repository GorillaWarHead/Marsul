import Foundation

@main enum GateTests {
 static func main(){
  var gate=BadgeGate()
  let a="/messages/t/1",b="/messages/t/2",c="/messages/t/3"
  func step(_ ids:[String],_ expected:String?,event:Bool=false,muted:Set<String>=[],count:Int?=nil,loaded:Int=15){
   let result=gate.observe(total:count ?? ids.count,loaded:loaded,ids:ids,muted:muted,hasEvent:event)
   precondition(result==expected,"Unexpected \(String(describing:result))")
  }
  step([a],nil)
  step([a],nil)
  step([a,b],b)
  precondition(gate.suppressesFollowUp(b))
  precondition(!gate.suppressesFollowUp(b))
  step([a,b],nil)
  step([],nil,loaded:0)
  step([a,b],nil)
  step([a],nil)
  step([a,b],nil)
  step([a],nil)
  gate.markRead([b])
  step([a,b],b)
  step([a,b,c],nil,muted:[c])
  step([],nil)
  step([a],nil,event:true)
  step([a],"row:inbox",count:2)
  precondition(gate.suppressesFollowUp(b))
  print("Native badge fallback, initial synchronization, duplicates, muted rows and title-only events passed")
 }
}
