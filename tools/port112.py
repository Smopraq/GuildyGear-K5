# Turns the addon's files (Lua 5.1, the 1.14 client) into files the 1.12 client can read (Lua 5.0): python3 -I tools/port112.py, in the source folder.
# Nothing is written twice by hand: change the addon's own files, then run this again. What the 1.12 client can't do itself is in
# tools/client112/Client.lua, and what it doesn't know (items, spells) in Data.lua, made by tools/make-data112.py.
# What changes: #x, x % y, ..., methods of strings, a loop's variables inside functions (Lua 5.0 has one for all rounds), locals of a repeat in
# its until, and for a file with a function that uses more than 32 of the file's locals (the most Lua 5.0 allows) those become fields of a table.
import re, shutil

TOKEN = re.compile(r'''(?P<space>\s+)|(?P<comment>--\[(?P<c>=*)\[.*?\](?P=c)\]|--[^\n]*)|(?P<name>[A-Za-z_]\w*)|(?P<number>0[xX][0-9a-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)
  |(?P<string>"(?:[^"\\\n]|\\.|\\\n)*"|'(?:[^'\\\n]|\\.|\\\n)*'|\[(?P<s>=*)\[.*?\](?P=s)\])|(?P<op>\.\.\.|\.\.|==|~=|<=|>=|[-+*/%^\#<>=(){}\[\];:,.])''', re.S | re.X)
KEYWORDS = set('and break do else elseif end false for function if in local nil not or repeat return then true until while'.split())
BINARY = {'or': (1, 1), 'and': (2, 2), '<': (3, 3), '>': (3, 3), '<=': (3, 3), '>=': (3, 3), '~=': (3, 3), '==': (3, 3), '..': (5, 4), '+': (6, 6), '-': (6, 6),
  '*': (7, 7), '/': (7, 7), '%': (7, 7), '^': (10, 9)}
STRING_METHODS = set('byte find format gmatch gsub len lower match rep reverse sub upper'.split())
SPREAD = ', '.join('a%d_' % i for i in range(1, 10))
MOST = 32

class Scope:
    def __init__(self, up, function, loop=False): self.up, self.function, self.names = up, function, {}
class Function:
    def __init__(self, up): self.up, self.upvalues, self.vararg = up, set(), False
class Var:
    count = 0
    def __init__(self, name, function, top): self.name, self.function, self.top, self.captured = name, function, top, False; Var.count += 1; self.id = Var.count

class Port:
    """Reads a file once and gives it back changed. Every part of the text is a list of strings and of functions that give one when all is known."""
    def __init__(self, text, name):
        self.name, self.tokens, at, before = name, [], 0, ''
        while at < len(text):
            m = TOKEN.match(text, at)
            assert m, (name, text[at:at + 40])
            kind = m.lastgroup if m.lastgroup not in ('c', 's') else 'comment' if m['comment'] else 'string'
            if kind in ('space', 'comment'): before += m[0]
            else:
                word = m[0]
                self.tokens.append((('key' if word in KEYWORDS else kind), word, before)); before = ''
            at = m.end()
        self.tokens.append(('end', '', before))
        self.at, self.worst, self.demote = 0, 0, False
        self.main = Function(None); self.main.vararg = True
        self.function, self.scope, self.globals, self.tops = self.main, Scope(None, self.main), set(), {}
        self.functions = [self.main]
        self.tree = self.block()
        assert self.peek() == 'end', (name, self.tokens[self.at - 3:self.at + 3])
        self.tree.append(self.tokens[self.at][2])
        self.worst = max(len(f.upvalues) for f in self.functions)
        self.demote = self.worst > MOST - 1
    def text(self):
        out = []
        def put(x):
            if isinstance(x, str): out.append(x)
            elif callable(x): put(x())
            else:
                for y in x: put(y)
        put(self.tree)
        return ''.join(out)
    # tokens
    def peek(self, n=0):
        kind, word, _ = self.tokens[self.at + n]
        return word if kind in ('key', 'op') else kind
    def take(self, want=None):
        assert want is None or self.peek() == want, (self.name, want, [t[1] for t in self.tokens[self.at - 8:self.at + 4]])
        _, word, before = self.tokens[self.at]; self.at += 1
        return before, word
    def taken(self, want=None): return ''.join(self.take(want))
    # names
    def open(self): self.scope = Scope(self.scope, self.function)
    def close(self): self.scope = self.scope.up
    def declare(self, name):
        top = self.function is self.main and self.scope.up is None
        var = Var(name, self.function, top)
        if top: self.tops.setdefault(name, []).append(var)
        self.scope.names[name] = var
        return var
    def find(self, name):
        s = self.scope
        while s:
            if name in s.names: return s.names[name]
            s = s.up
    def use(self, name):
        var = self.find(name)
        if not var: self.globals.add(name); return name
        f = self.function
        while f is not var.function: f.upvalues.add(var.id); var.captured = True; f = f.up
        return lambda: self.called(var)
    def called(self, var):
        if not (self.demote and var.top): return var.name
        n = self.tops[var.name].index(var)
        return 'L.' + var.name + (str(n + 1) + '_' if n else '')
    # statements
    def block(self):
        out = []
        while self.peek() not in ('end', 'else', 'elseif', 'until') and self.tokens[self.at][0] != 'end': out.append(self.statement())
        return out
    def inner(self):
        self.open(); b = self.block(); self.close(); return b
    def statement(self):
        w = self.peek()
        if w == ';': return [self.taken()]
        if w == 'if':
            out = [self.taken(), self.expr(), self.taken('then'), self.inner()]
            while self.peek() == 'elseif': out += [self.taken(), self.expr(), self.taken('then'), self.inner()]
            if self.peek() == 'else': out += [self.taken(), self.inner()]
            return out + [self.taken('end')]
        if w == 'while': return [self.taken(), self.expr(), self.taken('do'), self.inner(), self.taken('end')]
        if w == 'do': return [self.taken(), self.inner(), self.taken('end')]
        if w == 'repeat': return self.repeat()
        if w == 'for': return self.loop()
        if w == 'function': return self.named()
        if w == 'local': return self.local()
        if w == 'return':
            out = [self.taken()]
            if self.peek() not in ('end', 'else', 'elseif', 'until', ';') and self.tokens[self.at][0] != 'end': out.append(self.exprs())
            return out
        if w == 'break': return [self.taken()]
        out, call = self.suffixed()
        if call and self.peek() not in ('=', ','): return out
        out = [out]
        while self.peek() == ',': out += [self.taken(), self.suffixed()[0]]
        return out + [self.taken('='), self.exprs()]
    def repeat(self):
        before, _ = self.take('repeat')
        self.open()
        body = self.block()
        gap, _ = self.take('until')
        names, start = self.scope.names, self.at
        cond = self.expr()
        reads = {t[1] for t in self.tokens[start:self.at] if t[0] == 'name'} & set(names)
        self.close()
        if reads: return [before, 'while true do', body, gap, 'if', cond, ' then break end end']
        return [before, 'repeat', body, gap, 'until', cond]
    def loop(self):
        head = [self.taken('for')]
        names = [self.take('name')]
        while self.peek() == ',': self.take(); names.append(self.take('name'))
        head += [names[0][0], ', '.join(n for _, n in names), self.taken(), self.exprs(), self.taken('do')]
        self.open()
        vars = [self.declare(n) for _, n in names]
        body = self.block()
        self.close()
        def own():
            kept = [v.name for v in vars if v.captured]
            return ' local %s = %s' % (', '.join(kept), ', '.join(kept)) if kept else ''
        return head + [own, body, self.taken('end')]
    def named(self):
        out = [self.taken()]
        gap, name = self.take('name')
        out += [gap, self.use(name)]
        method = False
        while self.peek() in ('.', ':'): method = method or self.peek() == ':'; out += [self.taken(), self.taken('name')]
        return out + self.body(method)
    def local(self):
        before, _ = self.take('local')
        if self.peek() == 'function':
            f = self.taken()
            gap, name = self.take('name')
            var = self.declare(name)
            return [before, lambda: '' if self.demote and var.top else 'local', lambda: f if not (self.demote and var.top) else f.lstrip(), gap, lambda: self.called(var), self.body(False)]
        names = [self.take('name')]
        while self.peek() == ',': self.take(); names.append(self.take('name'))
        values = None
        if self.peek() == '=':
            self.take()
            if self.peek() == '...' and self.function is self.main: # the addon's own name and table
                self.take(); values = [' "GuildyGear-K5"' + (', GuildyGear' if len(names) > 1 else '')]
            else: values = self.exprs()
        vars = [self.declare(n) for _, n in names]
        def left():
            if self.demote and vars[0].top: return before + ', '.join(self.called(v) for v in vars) + (' =' if values else ' = nil')
            return before + 'local ' + ', '.join(v.name for v in vars) + (' =' if values else '')
        return [left, values or []]
    def body(self, method):
        f = Function(self.function); self.functions.append(f)
        outer, self.function = self.function, f
        self.open()
        if method: self.declare('self')
        out = [self.taken('(')]
        while self.peek() != ')':
            if self.peek() == '...':
                gap, _ = self.take(); f.vararg = True; out += [gap, SPREAD]
            elif self.peek() == ',': out.append(self.taken())
            else:
                gap, n = self.take('name'); self.declare(n); out += [gap, n]
        out += [self.taken(')'), self.block(), self.taken('end')]
        self.close(); self.function = outer
        return out
    # expressions
    def exprs(self):
        out = [self.expr()]
        while self.peek() == ',': out += [self.taken(), self.expr()]
        return out
    def expr(self, limit=0):
        w = self.peek()
        if w in ('not', '-', '#'):
            gap, _ = self.take()
            inside = self.expr(8)
            left = [gap, '_len(', inside, ')'] if w == '#' else [gap, w, inside]
        else: left = self.simple()
        while self.peek() in BINARY and BINARY[self.peek()][0] > limit:
            op = self.peek(); gap, _ = self.take()
            right = self.expr(BINARY[op][1])
            if op == '%':
                first = left
                lead = re.match(r'\s*', self.flat(first))[0]
                left = [lead, '_mod(', first, ',', right, ')']
            else: left = [left, gap, op, right]
        return left
    def flat(self, x): # the text in front; only its white space matters
        while not isinstance(x, str):
            if callable(x): return ''
            for y in x:
                if y != '' and y != []: x = y; break
            else: return ''
        return x
    def simple(self):
        w = self.peek()
        if w == 'number':
            gap, n = self.take(); return [gap, str(int(n, 16)) if n[:2].lower() == '0x' else n]
        if w == 'string':
            gap, s = self.take(); return [gap, re.sub(r'^\[=+\[|\]=+\]$', lambda m: m[0].replace('=', ''), s) if s[0] == '[' else s]
        if w in ('nil', 'true', 'false'): return [self.taken()]
        if w == '...': gap, _ = self.take(); assert self.function is not self.main, self.name; return [gap, SPREAD]
        if w == '{': return self.table()
        if w == 'function': return [self.taken(), self.body(False)]
        return self.suffixed()[0]
    def table(self):
        out = [self.taken('{')]
        while self.peek() != '}':
            if self.peek() == '[': out += [self.taken(), self.expr(), self.taken(']'), self.taken('='), self.expr()]
            elif self.peek() == 'name' and self.peek(1) == '=': out += [self.taken(), self.taken(), self.expr()]
            else: out.append(self.expr())
            if self.peek() in (',', ';'): out.append(self.taken())
        return out + [self.taken('}')]
    def suffixed(self):
        if self.peek() == '(': out = [self.taken(), self.expr(), self.taken(')')]
        else:
            gap, name = self.take('name'); out = [gap, self.use(name)]
        call = False
        while True:
            w = self.peek()
            if w == '.': out += [self.taken(), self.taken('name')]; call = False
            elif w == '[': out += [self.taken(), self.expr(), self.taken(']')]; call = False
            elif w == ':':
                gap = self.taken(); _, name = self.take('name')
                if name in STRING_METHODS:
                    args = self.args(); lead = re.match(r'\s*', self.flat(out))[0]
                    assert args[0].strip() == '(', self.name
                    empty = len(args) == 2
                    out = [lead, 'string.' + name + '(', out, '' if empty else ', ', args[1:]]
                else: out += [gap, name, self.args()]
                call = True
            elif w in ('(', '{', 'string'): out += self.args(); call = True
            else: return out, call
    def args(self):
        if self.peek() == '{': return [self.table()]
        if self.peek() == 'string': return [self.simple()]
        out = [self.taken('(')]
        if self.peek() != ')': out.append(self.exprs())
        return out + [self.taken(')')]

HEAD = 'setfenv(1, GuildyGear.env) '

def port(text, name):
    p = Port(text.replace('\r\n', '\n'), name)
    out = p.text()
    return HEAD + ('local L = {} ' if p.demote else '') + out, p

if __name__ == '__main__':
    addon, out = 'addon/GuildyGear-K5/', 'addon/GuildyGear-K5/Client112/'
    toc = open(addon + 'GuildyGear-K5_Vanilla.toc', encoding='utf-8').read()
    open(addon + 'GuildyGear-K5-Classic.toc', 'w', encoding='utf-8', newline='\n').write(toc) # the same under its older name, for a 1.14 client that only knows that one
    own = 'Client112\\Client.lua\nClient112\\Data.lua\n' # the 1.12 client only reads the file without anything behind its name
    for line in toc.split('\n'):
        name = line.split('\\')[-1]
        if line.startswith('#'): own += re.sub('^## Interface: .*', '## Interface: 11200', line) + '\n'
        elif line == 'Armory.lua': own += line + '\n'
        elif line and line != 'Libs\\LibStub.lua':
            own += 'Client112\\' + name + '\n'
            text, p = port(open(addon + line.replace('\\', '/'), encoding='utf-8', newline='').read(), name)
            open(out + name, 'w', encoding='utf-8', newline='\n').write(text)
            print('%-16s %s' % (name, 'locals in a table, one function used %d' % p.worst if p.demote else ''))
    head = [l for l in own.split('\n') if l.startswith('#')]
    open(addon + 'GuildyGear-K5.toc', 'w', encoding='utf-8', newline='\n').write('\n'.join(head + [l for l in own.split('\n') if not l.startswith('#')]))
    shutil.copy('tools/client112/Client.lua', out + 'Client.lua')
