// Temporary stub (Amplify -> SAM migration): the original handler needs aws-sdk v2,
// which nodejs22.x doesn't ship. This function is being deleted with its stack;
// all it has to do is tell CloudFormation the custom resource deleted fine.
const https = require('https');
const { URL } = require('url');
exports.handler = (event, context) => new Promise((resolve) => {
  const body = JSON.stringify({
    Status: 'SUCCESS', Reason: 'stub', PhysicalResourceId: event.PhysicalResourceId || context.logStreamName,
    StackId: event.StackId, RequestId: event.RequestId, LogicalResourceId: event.LogicalResourceId, Data: {},
  });
  const u = new URL(event.ResponseURL);
  const req = https.request({ hostname: u.hostname, path: u.pathname + u.search, method: 'PUT',
    headers: { 'content-type': '', 'content-length': Buffer.byteLength(body) } }, (res) => { res.resume(); res.on('end', resolve); });
  req.on('error', (e) => { console.log(e); resolve(); });
  req.end(body);
});
