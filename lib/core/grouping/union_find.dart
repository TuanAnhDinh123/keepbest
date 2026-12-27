/// Cấu trúc gom nhóm: A giống B, B giống C thì A, B, C chung một nhóm.
class UnionFind {
  UnionFind(int length) : _parent = List<int>.generate(length, (i) => i);

  final List<int> _parent;

  int find(int item) {
    var current = item;
    while (_parent[current] != current) {
      _parent[current] = _parent[_parent[current]];
      current = _parent[current];
    }
    return current;
  }

  void union(int a, int b) {
    _parent[find(b)] = find(a);
  }
}
