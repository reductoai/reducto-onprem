export default {
  extends: ["@commitlint/config-conventional"],
  rules: {
    "type-enum": [
      2,
      "always",
      [
        "feat",
        "fix",
        "perf",
        "deps",
        "revert",
        "docs",
        "refactor",
        "chore",
        "build",
        "ci",
        "test",
      ],
    ],
    "scope-enum": [
      1,
      "always",
      ["gcp", "aws", "azure", "shared", "helm", "docs", "ci", "deps", "release"],
    ],
    "subject-case": [0],
    "header-max-length": [2, "always", 100],
  },
};
