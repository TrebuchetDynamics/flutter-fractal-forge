import 'frm_ast.dart';
import 'frm_lexer.dart';
import 'frm_number_literal.dart';

/// Parser for a small Fractint-style .frm subset.
///
/// Current supported subset:
/// - Multiple formulas per file.
/// - `name { <init-stmts> : <iter-stmts> }`
/// - Stmts: `<ident> = <expr>` separated by newlines.
/// - Expr: numbers, identifiers, (re,im) complex literals, function calls
///   `name(args...)`, `+ - * /`, right-associative `^`, and parens.
/// - Bailout: the iter section may include one `<expr> <cmp> <expr>` condition
///   (`== != < <= > >=`); iteration continues while it holds.
bool isFrmStatementBoundary(FrmTokKind kind) =>
    kind == FrmTokKind.newline ||
    kind == FrmTokKind.colon ||
    kind == FrmTokKind.rBrace ||
    kind == FrmTokKind.eof;

bool isFrmFormulaBodyEnd(FrmTokKind kind) =>
    kind == FrmTokKind.rBrace || kind == FrmTokKind.eof;

final class FrmParser {
  FrmParser(String src) : _toks = FrmLexer(src).tokenize();

  final List<FrmTok> _toks;
  int _p = 0;

  /// Maximum nesting depth for an expression. Parenthesised groups and unary
  /// minus both recurse through [_parsePrimary]; without a bound, adversarial
  /// input like deeply nested `(((…)))` or a long `----…` chain would overflow
  /// the stack. Real formulas never approach this, so rejecting deeper input is
  /// a malformed-input contract, consistent with the finite/divisor seams.
  static const int _maxExprDepth = 256;
  int _exprDepth = 0;

  FrmFile parseFile() {
    final formulas = <FrmFormula>[];
    _skipNewlines();
    while (!_peekIs(FrmTokKind.eof)) {
      formulas.add(_parseFormula());
      _skipNewlines();
    }
    return FrmFile(formulas);
  }

  FrmFormula _parseFormula() {
    final nameTok = _expect(FrmTokKind.ident, 'Expected formula name');
    _skipNewlines();
    _expect(FrmTokKind.lBrace, 'Expected "{" after formula name');

    final init = <FrmStmt>[];
    final iter = <FrmStmt>[];

    _skipNewlines();
    while (!_peekIs(FrmTokKind.colon)) {
      _expectInitSectionContinues();
      final stmt = _parseStmt();
      init.add(stmt);
      _skipNewlines();
    }

    _expect(FrmTokKind.colon, 'Expected ":" separating init/iter');
    _skipNewlines();

    FrmBailout? bailout;
    while (!_peekIs(FrmTokKind.rBrace)) {
      if (_peekIs(FrmTokKind.eof)) {
        throw FormatException('Unterminated formula body', '', _peek().offset);
      }
      // A line is an assignment (`ident = expr`) or, otherwise, a bailout
      // condition (`expr <cmp> expr`). `==` is a distinct token from `=`, so
      // `z == c` is read as a comparison, not an assignment.
      if (_assignmentAhead()) {
        iter.add(_parseStmt());
      } else {
        if (bailout != null) {
          throw FormatException(
              'A formula may declare at most one bailout condition',
              '',
              _peek().offset);
        }
        bailout = _parseBailout();
      }
      _skipNewlines();
    }

    _expect(FrmTokKind.rBrace, 'Expected "}"');

    return FrmFormula(
        name: nameTok.lexeme, init: init, iter: iter, bailout: bailout);
  }

  bool _assignmentAhead() =>
      _peekIs(FrmTokKind.ident) && _peekAheadIs(1, FrmTokKind.eq);

  FrmBailout _parseBailout() {
    final left = _parseExpr();
    final op = _expectCmpOp();
    final right = _parseExpr();
    _expectStmtBoundary();
    return FrmBailout(left, op, right);
  }

  FrmCmpOp _expectCmpOp() {
    final tok = _peek();
    final op = switch (tok.kind) {
      FrmTokKind.lt => FrmCmpOp.lt,
      FrmTokKind.le => FrmCmpOp.le,
      FrmTokKind.gt => FrmCmpOp.gt,
      FrmTokKind.ge => FrmCmpOp.ge,
      FrmTokKind.eqEq => FrmCmpOp.eq,
      FrmTokKind.ne => FrmCmpOp.ne,
      _ => throw FormatException(
          'Expected a comparison operator in bailout condition',
          '',
          tok.offset),
    };
    _p++;
    return op;
  }

  FrmStmt _parseStmt() {
    final name = _expect(FrmTokKind.ident, 'Expected identifier').lexeme;
    _expect(FrmTokKind.eq, 'Expected "="');
    final expr = _parseExpr();
    _expectStmtBoundary();
    return FrmAssign(name, expr);
  }

  void _expectInitSectionContinues() {
    final tok = _peek();
    if (!isFrmFormulaBodyEnd(tok.kind)) return;
    if (tok.kind == FrmTokKind.eof) {
      throw FormatException('Unterminated formula body', '', tok.offset);
    }
    throw FormatException('Expected ":" in formula body', '', tok.offset);
  }

  void _expectStmtBoundary() {
    final tok = _peek();
    if (!isFrmStatementBoundary(tok.kind)) {
      throw FormatException('Expected newline after statement', '', tok.offset);
    }
  }

  FrmExpr _parseExpr() => _parseAddSub();

  FrmExpr _parseAddSub() {
    var expr = _parseMulDiv();
    while (true) {
      if (_match(FrmTokKind.plus)) {
        expr = FrmBinary(FrmBinaryOp.add, expr, _parseMulDiv());
        continue;
      }
      if (_match(FrmTokKind.minus)) {
        expr = FrmBinary(FrmBinaryOp.sub, expr, _parseMulDiv());
        continue;
      }
      return expr;
    }
  }

  FrmExpr _parseMulDiv() {
    var expr = _parseUnary();
    while (true) {
      if (_match(FrmTokKind.star)) {
        expr = FrmBinary(FrmBinaryOp.mul, expr, _parseUnary());
        continue;
      }
      if (_match(FrmTokKind.slash)) {
        expr = FrmBinary(FrmBinaryOp.div, expr, _parseUnary());
        continue;
      }
      return expr;
    }
  }

  /// Unary minus binds looser than `^` so `-z^2` parses as `-(z^2)`.
  FrmExpr _parseUnary() {
    if (_match(FrmTokKind.minus)) {
      // Guard the unary-minus recursion too: `----...` would otherwise overflow
      // the stack (the parens recursion is bounded in [_parsePrimary]).
      if (_exprDepth >= _maxExprDepth) {
        throw FormatException(
            'Expression nested too deeply', '', _peek().offset);
      }
      _exprDepth++;
      try {
        return FrmBinary(FrmBinaryOp.sub, const FrmNumber(0), _parseUnary());
      } finally {
        _exprDepth--;
      }
    }
    return _parsePower();
  }

  /// Power `^` is right-associative and binds tighter than unary minus, so the
  /// exponent itself may be a unary expression (`z^-2`).
  FrmExpr _parsePower() {
    final base = _parsePrimary();
    if (_match(FrmTokKind.caret)) {
      // Guard the exponent recursion too: `z^z^z^...` would otherwise overflow
      // the stack, because [_parsePrimary] has already released its count.
      if (_exprDepth >= _maxExprDepth) {
        throw FormatException(
            'Expression nested too deeply', '', _peek().offset);
      }
      _exprDepth++;
      try {
        return FrmBinary(FrmBinaryOp.pow, base, _parseUnary());
      } finally {
        _exprDepth--;
      }
    }
    return base;
  }

  FrmExpr _parsePrimary() {
    if (_exprDepth >= _maxExprDepth) {
      throw FormatException('Expression nested too deeply', '', _peek().offset);
    }
    _exprDepth++;
    try {
      return _parsePrimaryInner();
    } finally {
      _exprDepth--;
    }
  }

  FrmExpr _parsePrimaryInner() {
    if (_match(FrmTokKind.number)) {
      return FrmNumber(FrmNumberLiteral.fromToken(_prev()).parseFinite());
    }

    if (_match(FrmTokKind.ident)) {
      final name = _prev().lexeme;
      // `name(args...)` is a function call; a bare ident is a variable.
      if (_match(FrmTokKind.lParen)) {
        final args = <FrmExpr>[];
        if (!_peekIs(FrmTokKind.rParen)) {
          args.add(_parseExpr());
          while (_match(FrmTokKind.comma)) {
            args.add(_parseExpr());
          }
        }
        _expect(FrmTokKind.rParen, 'Expected ")" after function arguments');
        return FrmCall(name, args);
      }
      return FrmVar(name);
    }

    if (_match(FrmTokKind.lParen)) {
      // Could be (expr) or (re,im)
      final first = _parseExpr();
      if (_match(FrmTokKind.comma)) {
        final second = _parseExpr();
        _expect(FrmTokKind.rParen, 'Expected ")"');
        return FrmComplexLiteral(first, second);
      }
      _expect(FrmTokKind.rParen, 'Expected ")"');
      return first;
    }

    throw FormatException('Expected expression', '', _peek().offset);
  }

  void _skipNewlines() {
    while (_match(FrmTokKind.newline)) {}
  }

  bool _match(FrmTokKind kind) {
    if (_peekIs(kind)) {
      _p++;
      return true;
    }
    return false;
  }

  FrmTok _expect(FrmTokKind kind, String msg) {
    final tok = _peek();
    if (tok.kind != kind) {
      throw FormatException(msg, '', tok.offset);
    }
    _p++;
    return tok;
  }

  FrmTok _peek() => _toks[_p];
  FrmTok _prev() => _toks[_p - 1];
  bool _peekIs(FrmTokKind k) => _peek().kind == k;
  bool _peekAheadIs(int n, FrmTokKind k) {
    final i = _p + n;
    return i < _toks.length && _toks[i].kind == k;
  }
}
