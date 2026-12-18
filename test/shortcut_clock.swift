import Foundation

@main struct Checks {
  static func main() {
    var clock = ShortcutClock()
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT:0)!
    let start = Date(timeIntervalSince1970: 86390)
    func send(_ name:String,_ open:Bool,_ delta:Double){
      clock.record(name,opened:open,now:start.addingTimeInterval(delta),calendar:calendar)
    }
    send("a",true,0)
    send("a",true,1)
    send("b",false,5)
    send("a",false,30)
    send("a",false,40)
    precondition(clock.days == ["1970-01-01":10,"1970-01-02":20])
    send("a",true,50)
    send("b",true,65)
    send("a",false,67)
    send("b",false,70)
    precondition(clock.days["1970-01-02"]==40)
    send("a",true,80)
    send("a",false,30000)
    precondition(clock.days["1970-01-02"]==40)
    print("Clock checks passed")
  }
}
