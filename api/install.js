const fs = require("fs");
const path = require("path");

module.exports = (req, res) => {
  if (req.method !== "GET") {
    return res.status(405).send("Method not allowed");
  }

  const installers = {
    windows: "install.bat",
    mac: "install-mac.sh",
    linux: "install-linus.sh"
  };

  const os = req.query.os;
  const filename = installers[os];

  if (!filename) {
    return res.status(400).send("Invalid operating system");
  }

  const filePath = path.join(
    process.cwd(),
    "scripts",
    filename
  );

  try {
    const content = fs.readFileSync(filePath);

    res.setHeader("Content-Type", "text/plain; charset=utf-8");
    res.setHeader("Cache-Control", "no-store");
    res.setHeader("X-Content-Type-Options", "nosniff");

    return res.status(200).send(content);
  } catch (error) {
    console.error(error);
    return res.status(500).send("Installer unavailable");
  }
};