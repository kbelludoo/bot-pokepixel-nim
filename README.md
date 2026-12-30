# bot-pokepixel-nim ⚡

Automação autônoma nativa para **PokePixel** reescrita 100% em **Nim 2.2** com modelo de gerenciamento de memória ORC (`--mm:orc`), zero overhead de Garbage Collector e ultra-baixo consumo de memória RAM.

## 🚀 Destaques da Arquitetura Nim
- **100% Paridade de Heurística e Métricas**: Compatível com as métricas JSON de telemetria expostas na porta padrão (`3015`) sob `/api/status`.
- **Motor Anti-Detecção com Pacing e Jitter Orgânico**: Variação randômica de $\pm 20\%$ nos intervalos de caça e ações para evitar assinaturas temporais determinísticas.
- **Operação 24/7 Contínua sem Pausas Forçadas**: Otimizado para jogabilidade de idle contínua.
- **Assinatura Criptográfica HMAC-SHA256**: Suporte integral a autenticação por handoff, login e requisições com assinatura HMAC e idempotência.
- **Conexão Real-Time WebSocket**: Conexão com canal em tempo real para sincronização autoritativa de caçadas, capturas e combate.
- **Consumo de Memória Extremamente Reduzido**: Binário estático e compacto compilado via Zig toolchain.

## 📦 Compilação
```bash
nim c --os:linux --cpu:amd64 --gcc.exe:zigcc-linux-gnu.bat --gcc.linkerexe:zigcc-linux-gnu.bat -d:ssl -d:release -o:bot-pokepixel-linux-nim main.nim
```

## ⚙️ Configuração
Copie `accounts.example.json` para `accounts.json` e insira suas credenciais:
```json
[
  {
    "id": "acc-1",
    "name": "Treinador Principal",
    "enabled": true,
    "credentials": {
      "token": "seu-bearer-token",
      "email": "user@exemplo.com",
      "password": "senha-segura",
      "handoffCode": ""
    },
    "settings": {
      "huntTarget": "auto",
      "autoHunt": true,
      "autoHeal": true,
      "autoCapture": true,
      "autoDaily": true,
      "autoProfessions": true
    }
  }
]
```

## Mini IA especialista neste programa

Este programa tem uma mini IA dentro dele (`mini_ia.nim`), especialista somente nele: nao conversa, nao sabe do mundo e nao muda nenhuma regra do programa. Ela le medidas internas e ajusta o passo de aumento do backoff de reautenticacao (teto de 45000 ms segue como estava), dentro do limite 2000..15000 ms (padrao 5000 sem dados, comportamento atual preservado). Pesos ternarios -1/0/+1 (1,58 bit, empacotados 5 por byte), inferencia por soma/subtracao e aprendizado com o resultado do ajuste (`registrarResultado`). Teste: `nim c --mm:orc -d:release -r testar_mini_ia.nim`.

Log persistente da mini IA: cada aprendizado (`registrarResultado`) anexa uma linha legivel em `mini_ia.log` no diretorio de trabalho, no formato `ts=<epoch> entradas=<csv normalizado> ajuste=<saida> resultado=bom|ruim pesos=<hex ternario> sombra=<csv>`, sem segredo nem dado de conta. Ao iniciar, ela rele a ultima linha valida e retoma pesos e sombra, entao nao perde o que coletou ao reiniciar; apagar `mini_ia.log` zera o aprendizado. O caminho e parametrizavel em `novaMiniIaPokePixel(caminho)` e `""` desliga o log.
