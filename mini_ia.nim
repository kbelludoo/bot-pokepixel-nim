## Mini IA especialista do bot-pokepixel-nim: entende somente deste
## programa, nao conversa e nao sabe do mundo. Ela ajusta
## o passo de aumento do backoff de reautenticacao (teto de 45000 ms segue como estava), dentro do limite
## 2000..15000 ms (padrao 5000 sem dados).
##
## Pesos ternarios -1/0/+1 (1,58 bit estilo BitNet), empacotados
## 5 por byte; inferencia e soma/subtracao. O aprendizado usa
## pesos-sombra float e requantiza: ajuste que funcionou reforca
## o peso, o que nao funcionou enfraquece. Nenhuma regra do
## programa muda: so o parametro interno acima, com limite.

import std/[math, os, strutils, times]

const
  AjusteBase* = 5000
  AjusteMinimo* = 2000
  AjusteMaximo* = 15000
  AjustePasso* = 4000
  NumMedidas* = 4
  ArquivoLogPadrao* = "mini_ia.log"  ## log legivel do aprendizado

type
  MedidasPokePixel* = object
    falhasAuthSeguidas*: float  ## falhas seguidas de reautenticacao
    latenciaLoginMs*: float  ## latencia do login HTTP em ms
    minutosSessao*: float  ## minutos de sessao antes da queda
    contasAtivas*: float  ## contas ativas no processo
  MiniIaPokePixel* = object
    sombra: array[NumMedidas, float]
    pesos*: array[NumMedidas, int]  ## ternarios: -1, 0 ou +1
    caminhoLog*: string  ## "" desliga o log persistente

proc carregarLogMiniIa*(ia: var MiniIaPokePixel)
proc salvarLogMiniIa(ia: MiniIaPokePixel, m: MedidasPokePixel, funcionou: bool)

proc novaMiniIaPokePixel*(caminhoLog = ArquivoLogPadrao): MiniIaPokePixel =
  ## Pesos iniciais de especialista deste programa.
  result.pesos = [1, 1, -1, 0]
  for i in 0 ..< NumMedidas:
    result.sombra[i] = result.pesos[i].float
  result.caminhoLog = caminhoLog
  result.carregarLogMiniIa()

proc vetor(m: MedidasPokePixel): array[NumMedidas, float] =
  ## Medidas internas normalizadas 0..1 pela referencia de cada uma.
  [
    clamp(m.falhasAuthSeguidas / 5.0, 0.0, 1.0),
    clamp(m.latenciaLoginMs / 5000.0, 0.0, 1.0),
    clamp(m.minutosSessao / 60.0, 0.0, 1.0),
    clamp(m.contasAtivas / 10.0, 0.0, 1.0),
  ]

proc passoBackoffMs*(ia: MiniIaPokePixel, m: MedidasPokePixel,
                 base = AjusteBase): int =
  ## Ajuste com limite explicito; sem dados (medidas zeradas)
  ## devolve a base, preservando o comportamento atual.
  let x = vetor(m)
  var soma = 0.0
  for i in 0 ..< NumMedidas:
    soma += ia.pesos[i].float * x[i]  # soma/subtracao, sem multiplicar peso
  clamp(base + int(soma * AjustePasso.float), AjusteMinimo, AjusteMaximo)

proc registrarResultado*(ia: var MiniIaPokePixel, m: MedidasPokePixel,
                         funcionou: bool) =
  ## Aprende com o resultado do ajuste e requantiza para ternario.
  let x = vetor(m)
  let sinal = if funcionou: 1.0 else: -1.0
  for i in 0 ..< NumMedidas:
    if ia.pesos[i] != 0:
      ia.sombra[i] += 0.2 * sinal * ia.pesos[i].float * x[i]
    else:
      ia.sombra[i] += 0.2 * sinal * x[i]
    ia.sombra[i] = clamp(ia.sombra[i], -1.5, 1.5)
    ia.pesos[i] = if ia.sombra[i] > 0.33: 1
                  elif ia.sombra[i] < -0.33: -1
                  else: 0
  ia.salvarLogMiniIa(m, funcionou)

proc empacotarTernario*(pesos: openArray[int]): seq[byte] =
  ## Pesos -1/0/+1 empacotados 5 por byte (base 3, 1,6 bit/peso).
  var i = 0
  while i < pesos.len:
    var valor = 0
    var mult = 1
    for j in 0 ..< 5:
      if i + j < pesos.len:
        valor += (clamp(pesos[i + j], -1, 1) + 1) * mult
      mult *= 3
    result.add(byte(valor))
    i += 5

proc desempacotarTernario*(bytes: openArray[byte],
                           quantidade: int): seq[int] =
  for n in 0 ..< quantidade:
    var valor = int(bytes[n div 5])
    for _ in 0 ..< (n mod 5): valor = valor div 3
    result.add(valor mod 3 - 1)

proc pesosEmpacotados*(ia: MiniIaPokePixel): seq[byte] =
  empacotarTernario(ia.pesos)

proc pesosHex(ia: MiniIaPokePixel): string =
  for b in ia.pesosEmpacotados():
    result.add(toHex(int(b), 2).toLowerAscii())

proc salvarLogMiniIa(ia: MiniIaPokePixel, m: MedidasPokePixel, funcionou: bool) =
  ## Anexa uma linha legivel por aprendizado: IA ou programador le o
  ## arquivo e ve entradas, ajuste, resultado e pesos coletados.
  ## Sem segredo nem dado de conta. Falha de escrita nunca quebra o bot.
  if ia.caminhoLog.len == 0: return
  try:
    var entradas, sombras: seq[string]
    for v in vetor(m): entradas.add(formatFloat(v, ffDecimal, 4))
    for v in ia.sombra: sombras.add(formatFloat(v, ffDecimal, 4))
    let linha = "ts=" & $int(epochTime()) &
      " entradas=" & entradas.join(",") &
      " ajuste=" & $ia.passoBackoffMs(m) &
      " resultado=" & (if funcionou: "bom" else: "ruim") &
      " pesos=" & ia.pesosHex() &
      " sombra=" & sombras.join(",")
    var f: File
    if open(f, ia.caminhoLog, fmAppend):
      f.writeLine(linha)
      f.close()
  except CatchableError:
    discard

proc carregarLogMiniIa*(ia: var MiniIaPokePixel) =
  ## Ao iniciar, retoma pesos e sombra da ultima linha valida do log:
  ## ela nao perde o que coletou ao reiniciar. Log ausente ou
  ## corrompido mantem os pesos iniciais, sem crash.
  if ia.caminhoLog.len == 0 or not fileExists(ia.caminhoLog): return
  try:
    let linhas = readFile(ia.caminhoLog).splitLines()
    let inicio = max(0, linhas.len - 1000)  # so as ultimas 1000 linhas
    for idx in countdown(linhas.len - 1, inicio):
      try:
        var pesosHex, sombraCsv = ""
        for token in linhas[idx].split(' '):
          if token.startsWith("pesos="): pesosHex = token[6 .. ^1]
          elif token.startsWith("sombra="): sombraCsv = token[7 .. ^1]
        if pesosHex.len < 2 or pesosHex.len mod 2 != 0: continue
        var bytes: seq[byte]
        var i = 0
        while i < pesosHex.len:
          bytes.add(byte(parseHexInt(pesosHex[i .. i + 1])))
          i += 2
        if bytes.len * 5 < NumMedidas: continue
        let pesos = desempacotarTernario(bytes, NumMedidas)
        var valido = true
        for p in pesos:
          if p < -1 or p > 1: valido = false
        if not valido: continue
        for j in 0 ..< NumMedidas:
          ia.pesos[j] = pesos[j]
          ia.sombra[j] = pesos[j].float
        let partes = sombraCsv.split(',')
        if partes.len == NumMedidas:
          for j in 0 ..< NumMedidas:
            ia.sombra[j] = clamp(parseFloat(partes[j]), -1.5, 1.5)
        return
      except CatchableError:
        continue
  except CatchableError:
    discard
