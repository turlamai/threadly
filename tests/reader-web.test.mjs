import test from "node:test";
import assert from "node:assert/strict";
import {forumURL,topicTarget,imageURL,requestEpoch,stamp} from "../host/public/reader-core.mjs";
test("reject executable, local, credential-bearing and malformed URLs",()=>{
  for (const url of ["javascript:alert(1)","data:text/html,x","file:///tmp/a","http://user:pass@example.org","http://["])
    assert.equal(forumURL(url),null);
});
test("only forum-origin images and topic routes are accepted",()=>{
  assert.equal(imageURL("/uploads/a.png"),"https://racket.discourse.group/uploads/a.png");
  assert.equal(imageURL("https://racket.discourse.group.evil.test/a.png"),null);
  assert.equal(imageURL("//evil.test/a.png"),null);
  assert.equal(imageURL("http://racket.discourse.group/a.png"),null);
  assert.deepEqual(topicTarget("/t/hello/42/3"),{id:"42",post:3});
  assert.deepEqual(topicTarget("/t/42"),{id:"42",post:null});
  assert.deepEqual(topicTarget("/t/42/3"),{id:"42",post:3});
  assert.equal(imageURL(""),null);
  assert.equal(topicTarget("https://evil.test/t/hello/42"),null);
});
test("superseded requests cannot commit",()=>{
  const epoch=requestEpoch(),a=epoch.next(),b=epoch.next();
  assert.equal(epoch.current(a),false); assert.equal(epoch.current(b),true);
});
test("relative timestamps are bounded and invalid values are empty",()=>{
  assert.equal(stamp("2026-12-10T10:00:00Z",Date.parse("2026-12-10T12:00:00Z")),"2h");
  assert.equal(stamp("invalid"),""); assert.equal(stamp(null),"");
});
