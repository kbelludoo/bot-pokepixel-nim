## Teste da mini IA do bot-pokepixel-nim: empacotamento ternario,
## limite do ajuste e aprendizado mudando a saida.
import std/[unittest, os, strutils]
import mini_ia

suite "mini IA bot-pokepixel-nim":
  test "empacotamento ternario 5 por byte sem erro":
    var pesos: seq[int]
    for i in 0 ..< 20: pesos.add((i mod 3) - 1)
    let bytes = empacotarTernario(pesos)
    check bytes.len == 4
    check desempacotarTernario(bytes, 20) == pesos

  test "sem dados devolve a base e extremo respeita o limite":
    let ia = novaMiniIaPokePixel("")
    check ia.passoBackoffMs(MedidasPokePixel()) == AjusteBase
    var m = MedidasPokePixel()
    m.falhasAuthSeguidas = 1000.0
    let ajuste = ia.passoBackoffMs(m)
    check ajuste >= AjusteMinimo and ajuste <= AjusteMaximo

  test "aprendizado muda a saida":
    var ia = novaMiniIaPokePixel("")
    var m = MedidasPokePixel()
    m.falhasAuthSeguidas = 5.0
    let antes = ia.passoBackoffMs(m)
    for _ in 1 .. 30:
      ia.registrarResultado(m, funcionou = false)
    let depois = ia.passoBackoffMs(m)
    echo "  ajuste antes=", antes, " depois de aprender=", depois,
         " pesos=", ia.pesos, " empacotados=", ia.pesosEmpacotados().len, " byte(s)"
    check depois != antes
  test "log persistente: aprende, grava legivel e retoma ao reiniciar":
    let caminho = getTempDir() / "mini_ia_bot-pokepixel-nim_teste.log"
    if fileExists(caminho): removeFile(caminho)
    var ia = novaMiniIaPokePixel(caminho)
    var m = MedidasPokePixel()
    m.falhasAuthSeguidas = 5.0
    for _ in 1 .. 30:
      ia.registrarResultado(m, funcionou = false)
    check fileExists(caminho)
    let conteudo = readFile(caminho)
    check "entradas=" in conteudo
    check "resultado=ruim" in conteudo
    check "pesos=" in conteudo
    echo "  ultima linha do log: ", conteudo.splitLines()[^2]
    var retomada = novaMiniIaPokePixel(caminho)
    check retomada.pesos == ia.pesos
    check retomada.passoBackoffMs(m) == ia.passoBackoffMs(m)
    removeFile(caminho)
    check novaMiniIaPokePixel(caminho).pesos == novaMiniIaPokePixel("").pesos
    writeFile(caminho, "linha corrompida sem pesos\\n")
    check novaMiniIaPokePixel(caminho).pesos == novaMiniIaPokePixel("").pesos
    removeFile(caminho)
