<img src="docs/icone.png" width="128" alt="Ícone do DockUD22">

# DockUD22

App de barra de menus para Mac que acompanha a **Dell Universal Dock UD22**.

> Projeto independente, sem vínculo com a Dell. "Dell" é marca do respectivo dono.

<p align="center">
  <img src="docs/painel.png" width="337" alt="Painel do DockUD22 na barra de menus, com a dock em 3D, temperatura, ventoinha e monitores">
</p>

<p align="center">
  Na barra de menus, o ícone e a temperatura ficam sempre à vista:<br>
  <img src="docs/barra.png" width="62" alt="Ícone da dock e 59° na barra de menus">
</p>

## O que mostra

- Temperatura da dock, com gráfico da última hora e aviso de superaquecimento
- Rotação da ventoinha
- Monitores externos conectados
- Aparelhos USB e discos (com botão de ejetar)
- Rede da dock, tráfego ao vivo e teste de velocidade
- Dock em 3D

## Baixar

Pegue o `DockUD22.zip` na [página de Releases](https://github.com/RazielID752/DockUD22/releases/latest), descompacte e arraste o app para **Aplicativos**.

O app não é notarizado pela Apple, então o macOS bloqueia a primeira abertura. Tente abrir uma vez e depois vá em **Ajustes do Sistema → Privacidade e Segurança → Abrir Mesmo Assim**.

## Compilar do código

Requer macOS 13 ou mais novo e as ferramentas de linha de comando do Xcode (`xcode-select --install`).

```bash
git clone https://github.com/RazielID752/DockUD22.git
cd DockUD22
bash build.sh
open build/DockUD22.app
```

## Segurança

O app só **lê** o controlador da dock; não grava nada nele. O protocolo foi descoberto por
engenharia reversa e pode não valer para outras versões de firmware. Use por sua conta e risco.

O controle manual da ventoinha está comentado no código: não há um jeito confirmado de voltar
ao modo automático sem tirar a dock da tomada.

## Apoie

Se o app for útil, deixe uma estrela ⭐ e conte nas *issues* como ele se comportou na sua dock.

## Licença

[MIT](LICENSE)
