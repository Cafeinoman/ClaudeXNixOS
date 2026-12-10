# Machine "NixKS" : Kimsufi KS-5 (Xeon E3-1270 v6, sans iGPU, 32 Go, 2 x 2 To en RAID 1).
# Rôle : serveur principal (développement, seedbox, streaming).
#
# Installée le 11/11/2026. Chaque option ci-dessous dépend d'un fichier absent d'une machine
# neuve ; l'activer AVANT d'avoir ce fichier casse l'évaluation ou le démarrage du service :
#   - backup, recyclarr : secrets/NixKS.yaml (sops) — DANS GIT avant le rebuild ;
#   - seedbox.vpn : /var/lib/secrets/proton.conf — sur le serveur avant le rebuild ;
#   - locanalyse : archive dans /var/lib/locanalyse-src/ (sinon l'évaluation échoue) ;
#   - duckdns : duckdns_token dans secrets/NixKS.yaml ;
#   - flo : archive dans /var/lib/flo-src/ (nom avec le commit), flo_oauth_token et flo_login dans secrets/NixKS.yaml.
let
  common = import ../../settings-common.nix;
in
common // {
  hostName = "NixKS";

  # Deux disques → RAID 1 logiciel (miroir mdadm), 2 To utiles. Confirmés par `lsblk` le
  # 11/11/2026 (HGST HUS724020ALA640). Ne pas modifier : seul disko (réinstallation) s'en sert.
  disks = [ "/dev/sda" "/dev/sdb" ];

  lowSpecHardware = false;

  # Port série du SoL : table ACPI SPCR lue le 14/11/2026 → 0x3F8 (ttyS0) à 115200 bauds.
  # Pris en compte au prochain redémarrage seulement (ligne de commande du noyau).
  serialConsole = "ttyS0,115200n8";

  # Mêmes services qu'atom (déménagement, README) : l'état des applications est importé
  # ensuite avec migrate-app-state.sh. Recyclarr échoue (clés API d'atom) jusqu'à cet import.
  seedbox = common.seedbox // {
    enable = true;
    bazarr = false;
    lidarr = false;
    vpn = true;        # /var/lib/secrets/proton.conf déposé AVANT le rebuild
    recyclarr = true;  # sonarr_api_key / radarr_api_key d'atom, dans secrets/NixKS.yaml
  };

  # Sauvegarde B2 nocturne, dépôt b2:NixOS-save:NixKS.
  backup = common.backup // {
    enable = true;
  };

  # Adresse publique de Locanalyse : nom gratuit mis à jour chaque jour (modules/duckdns.nix,
  # jeton duckdns_token dans secrets/NixKS.yaml).
  duckdns = { domain = "locanalyse"; };

  # Seul service exposé à Internet (80/443/8443). publicHost est inscrit dans les codes de
  # jumelage : le nom DuckDNS survit aux changements de serveur (seul le DNS bouge).
  # narHash = celui d'atom (dist 2.0.0-dev+08cd29d), vérifié sur l'archive le 14/11/2026.
  locanalyse = common.locanalyse // {
    enable = true;
    publicHost = "locanalyse.duckdns.org";
    narHash = "sha256-fWFM9+1UBx7H1X601mv1efek2KjPva7R4qw4jPRDX78=";
    memoryMax = "3G";
  };

  # Flo, sur le tailnet seulement (tailscale serve, jamais Funnel). Le nom du tailnet est déjà public (journaux de
  # transparence des certificats HTTPS) ; l'identité admise, elle, est dans sops (flo_login).
  flo = common.flo // {
    enable = true;
    # Archive du commit e2877d2 de flo (branche claude/J2-L6-module-nixos) ; à refaire après fusion (`just archive`).
    archive = "/var/lib/flo-src/flo-e2877d2.tar.gz";
    narHash = "sha256-i/9L0MR4qIKnqtlKy4+VhPHTQQvXLlyU9F4nlenAXBk=";
    origin = "https://nixks.tail0d1af5.ts.net";
  };

  streaming = common.streaming // {
    jellyfin = true;        # films et séries, client sur TV / téléphone / navigateur
    seerr = true;           # catalogue de demandes « à la Netflix », branché sur Sonarr/Radarr
    navidrome = false;      # musique (API Subsonic : apps Symfonium, Substreamer, Feishin…)
    audiobookshelf = false; # livres audio et podcasts, avec reprise de lecture
    smb = true;             # partage SMB en lecture seule de /srv/data/media, via Tailscale
    # Exposer Jellyfin sur Internet en HTTPS, pour des appareils sans Tailscale.
    # null = accès uniquement via Tailscale (recommandé). Ex. : "jellyfin.mondomaine.fr"
    publicDomain = null;
  };
}
