ObjC.import("AppKit");

function run(argv) {
    if (!argv.length) return;
    var pb = $.NSPasteboard.generalPasteboard;
    pb.clearContents;
    var urls = $.NSMutableArray.alloc.init;
    for (var i = 0; i < argv.length; i++) {
        urls.addObject($.NSURL.fileURLWithPath(argv[i]));
    }
    pb.writeObjects(urls);
    // Allow asynchronous XPC flush to pasteboardd before process exit
    $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.05));
}
