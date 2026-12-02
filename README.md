# deviammacos

Visual estilo macOS, em modo escuro, para **Debian 13 com Xfce**. Inclui barra superior translúcida, dock centralizada, janelas com vidro fosco, ícones e cursor WhiteSur, widgets de relógio e sistema e papel de parede espacial.

![Papel de parede](wallpapers/espaco.jpg)

## Instalar

Abra o **Terminal** na área de trabalho (não use sudo) e rode:

```bash
curl -fsSL https://raw.githubusercontent.com/Armandorocha13/deviammacos/main/install.sh | bash
```

O script pede sua senha uma vez e leva de 10 a 20 minutos. No fim, **saia da sessão e entre de novo**.

### Notebook mais fraco

Para instalar sem o desfoque (vidro fosco), que é o efeito mais pesado:

```bash
curl -fsSL https://raw.githubusercontent.com/Armandorocha13/deviammacos/main/install.sh | bash -s -- --leve
```

## Outras opções

| Opção | O que faz |
|---|---|
| `--leve` | Sombras e cantos arredondados, sem desfoque |
| `--sem-widgets` | Não instala os widgets de relógio e sistema |
| `--sem-login` | Não altera a tela de login |
| `--desfazer` | Volta ao visual que existia antes da instalação |

As opções vão depois de `bash -s --`, por exemplo: `... | bash -s -- --leve --sem-widgets`

## Depois de instalado

```bash
deviammacos-modo leve        # tira o desfoque se ficar lento
deviammacos-modo completo    # volta o vidro fosco
deviammacos-modo desligado   # desliga os efeitos
```

O registro da instalação fica em `~/.local/share/deviammacos/install.log`.

## O que é instalado

- Tema [WhiteSur](https://github.com/vinceliuice/WhiteSur-gtk-theme): janelas, ícones e cursor
- **picom**: vidro fosco, sombras, cantos arredondados e animações
- **Conky**: widgets de relógio e de CPU, memória e disco
- **Painel do Xfce**: barra superior e dock (plugin docklike)
- Fonte **Inter** e papel de parede espacial (`wallpapers/espaco.jpg`)

Rodar o script de novo é seguro: ele só reaplica as configurações.
