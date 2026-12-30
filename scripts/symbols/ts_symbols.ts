#!/usr/bin/env bun
import { Node, Project } from "ts-morph";

const [command, tsconfig, file, line, column, newName] = Bun.argv.slice(2);

if (!["references", "rename"].includes(command) || !tsconfig || !file || !line || !column) {
  console.error("usage: ts_symbols.ts references|rename TSCONFIG FILE LINE COLUMN [NEW_NAME]");
  process.exit(2);
}

const project = new Project({ tsConfigFilePath: tsconfig });
const source = project.getSourceFileOrThrow(file);
const position = source.compilerNode.getPositionOfLineAndCharacter(Number(line) - 1, Number(column) - 1);
const node = source.getDescendantAtPos(position);
if (!node || !Node.isIdentifier(node)) {
  console.error("no identifier at the position");
  process.exit(1);
}

if (command === "references") {
  for (const reference of node.findReferencesAsNodes()) {
    const start = reference.getSourceFile().getLineAndColumnAtPos(reference.getStart());
    console.log(`${reference.getSourceFile().getFilePath()}:${start.line}:${start.column}`);
  }
} else {
  if (!newName) {
    console.error("rename needs NEW_NAME");
    process.exit(2);
  }
  node.rename(newName);
  project.saveSync();
}
