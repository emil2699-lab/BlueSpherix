import type { NextConfig } from "next";

const isGitHubPages = process.env.GITHUB_ACTIONS === "true" && process.env.BLUESPHERIX_DESKTOP_BUILD !== "true";

const nextConfig: NextConfig = {
  reactStrictMode: true,
  output: "export",
  trailingSlash: true,
  basePath: isGitHubPages ? "/BlueSpherix" : "",
  images: {
    unoptimized: true,
  },
};

export default nextConfig;
