const http = require("node:http");

http.createServer((_req, res) => {
  res.writeHead(302, { Location: "http://localhost:3002/admin" });
  res.end();
}).listen(5001, "0.0.0.0", () => console.log("Legacy portal address redirects to the Node admin portal"));
