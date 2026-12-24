// SPDX-License-Identifier: GPL-3.0-or-later
//
// Shared file-tree builder for the torrent file dialog and the detail panel.

.pragma library

function build(list) {
    const nodes = {};
    const roots = [];
    for (let i = 0; i < list.length; i++) {
        const name = String(list[i].name || "");
        const parts = name.split("/");
        const pieces = [];
        for (let p = 0; p < parts.length; p++)
            if (parts[p] !== "")
                pieces.push(parts[p]);
        if (pieces.length === 0)
            continue;

        let parent = null;
        const ancestors = [];
        let path = "";
        for (let p = 0; p < pieces.length - 1; p++) {
            path = path !== "" ? path + "/" + pieces[p] : pieces[p];
            const key = "d:" + path;
            let folder = nodes[key];
            if (!folder) {
                folder = {
                    kind: "folder",
                    key: key,
                    label: pieces[p],
                    children: [],
                    fileIds: [],
                    size: 0,
                    ancestors: ancestors.slice(),
                    parentKey: parent ? parent.key : ""
                };
                nodes[key] = folder;
                if (parent)
                    parent.children.push(folder);
                else
                    roots.push(folder);
            }
            parent = folder;
            ancestors.push(key);
        }

        const size = Number(list[i].size) || 0;
        const fileNode = {
            kind: "file",
            key: "f:" + i,
            label: pieces[pieces.length - 1],
            fileId: i,
            size: size,
            ancestors: ancestors.slice(),
            parentKey: parent ? parent.key : ""
        };
        nodes[fileNode.key] = fileNode;
        if (parent)
            parent.children.push(fileNode);
        else
            roots.push(fileNode);
        for (const folderKey of ancestors) {
            const folder = nodes[folderKey];
            folder.fileIds.push(i);
            folder.size += size;
        }
    }
    return { nodes: nodes, roots: roots };
}

function defaultExpanded(nodes) {
    const expanded = {};
    for (const key in nodes) {
        const node = nodes[key];
        if (node.kind === "folder")
            expanded[key] = node.ancestors.length === 0;
    }
    return expanded;
}

function collectVisible(roots, nodes, expandedMap) {
    const out = [];
    function walk(list) {
        for (let i = 0; i < list.length; i++) {
            const node = list[i];
            out.push({
                nodeKey: node.key,
                nodeLabel: node.label,
                nodeKind: node.kind,
                nodeDepth: node.ancestors.length,
                nodeSize: node.size,
                fileId: node.fileId !== undefined ? node.fileId : -1
            });
            if (node.kind === "folder" && expandedMap[node.key] === true)
                walk(node.children);
        }
    }
    walk(roots);
    return out;
}
