{...}: {
  flake.nixosModules.bookorbit = {
    config,
    inputs,
    pkgs,
    ...
  }: let
    # bookorbitImage = "ghcr.io/bookorbit/bookorbit:2.5.0";
    bookorbitImage = "ghcr.io/bookorbit/bookorbit:latest";
    postgresImage = "pgvector/pgvector:pg18";
  in {
    #
    # Secrets
    #

    sops.secrets."bookorbit-postgres-password" = {
      sopsFile = ../secrets/bookorbit.yaml;
      key = "postgres_password";
    };

    sops.secrets."bookorbit-jwt-secret" = {
      sopsFile = ../secrets/bookorbit.yaml;
      key = "jwt_secret";
    };

    sops.secrets."bookorbit-setup-bootstrap-token" = {
      sopsFile = ../secrets/bookorbit.yaml;
      key = "setup_bootstrap_token";
    };

    sops.secrets."bookorbit-request-encryption-key" = {
      sopsFile = ../secrets/bookorbit.yaml;
      key = "request_encryption_key";
    };

    #
    # Secret environment files
    #

    sops.templates."bookorbit-app.env" = {
      mode = "0400";

      content = ''
        POSTGRES_PASSWORD=${config.sops.placeholder."bookorbit-postgres-password"}
        JWT_SECRET=${config.sops.placeholder."bookorbit-jwt-secret"}
        SETUP_BOOTSTRAP_TOKEN=${config.sops.placeholder."bookorbit-setup-bootstrap-token"}
        BOOK_REQUEST_ENCRYPTION_KEY=${config.sops.placeholder."bookorbit-request-encryption-key"}
      '';
    };

    sops.templates."bookorbit-db.env" = {
      mode = "0400";

      content = ''
        POSTGRES_PASSWORD=${config.sops.placeholder."bookorbit-postgres-password"}
      '';
    };

    #
    # Docker containers
    #

    virtualisation.oci-containers = {
      backend = "docker";

      containers = {
        bookorbit-db = {
          serviceName = "bookorbit-db";

          image = postgresImage;
          pull = "missing";

          environment = {
            POSTGRES_USER = "bookorbit";
            POSTGRES_DB = "bookorbit";
            PGDATA = "/var/lib/postgresql/data/pgdata";
          };

          environmentFiles = [
            config.sops.templates."bookorbit-db.env".path
          ];

          volumes = [
            "bookorbit-postgres:/var/lib/postgresql/data"
          ];

          ports = [
            "127.0.0.1:5433:5432"
          ];
        };

        bookorbit = {
          serviceName = "bookorbit";

          image = bookorbitImage;
          pull = "always";

          dependsOn = [
            "bookorbit-db"
          ];

          environment = {
            NODE_ENV = "production";
            PORT = "3000";
            TZ = "America/Toronto";

            POSTGRES_HOST = "127.0.0.1";
            POSTGRES_PORT = "5433";
            POSTGRES_USER = "bookorbit";
            POSTGRES_DB = "bookorbit";

            APP_URL = "https://books.wijeproject.com";
            CLIENT_URL = "https://books.wijeproject.com";

            PUID = "2000";
            PGID = "2000";

            BOOKORBIT_FIX_PERMISSIONS = "true";

            #
            # Existing library on Gargantua
            #
            LIBRARY_BROWSE_ROOT = "/storage/books-library";

            #
            # BookOrbit staging area
            #
            BOOK_DOCK_PATH = "/storage/Downloads/.bookorbit-dock";

            NODE_MAX_OLD_SPACE_SIZE = "2048";
            LOG_LEVEL = "info";
          };

          environmentFiles = [
            config.sops.templates."bookorbit-app.env".path
          ];

          volumes = [
            "bookorbit-app:/data"
            "/storage:/storage"
            "${inputs.bookorbit-open-plugins}/indexers/project-gutenberg:/data/plugins/indexers/project-gutenberg"
            "${inputs.bookorbit-open-plugins}/indexers/librivox:/data/plugins/indexers/librivox"
            "${inputs.bookorbit-plugins-extra}/indexers/libgen:/data/plugins/indexers/libgen"
          ];

          extraOptions = [
            "--network=host"
            "--init"

            "--read-only"
            "--tmpfs=/tmp"

            "--security-opt=no-new-privileges:true"

            "--cap-drop=ALL"
            "--cap-add=CHOWN"
            "--cap-add=DAC_OVERRIDE"
            "--cap-add=FOWNER"
            "--cap-add=SETGID"
            "--cap-add=SETUID"
          ];
        };
      };
    };

    #
    # BookOrbit startup
    #

    systemd.services.bookorbit = {
      unitConfig.RequiresMountsFor = [
        "/storage"
      ];

      preStart = ''
        ${pkgs.coreutils}/bin/mkdir -p \
          /storage/Downloads/.bookorbit-dock

        until ${pkgs.postgresql_18}/bin/pg_isready \
          -h 127.0.0.1 \
          -p 5433 \
          -U bookorbit \
          -d bookorbit
        do
          sleep 1
        done
      '';
    };

    #
    # Traefik
    #

    services.traefik.dynamicConfigOptions.http = {
      routers.bookorbit = {
        rule = "Host(`books.wijeproject.com`)";

        entryPoints = [
          "websecure"
          "websecure-ext"
        ];

        service = "bookorbit";

        tls.certResolver = "cloudflare";

        middlewares = [
          "bookorbit-headers"
        ];
      };

      services.bookorbit.loadBalancer.servers = [
        {
          url = "http://127.0.0.1:3000";
        }
      ];

      middlewares.bookorbit-headers.headers.customResponseHeaders = {
        X-Robots-Tag = "noindex,nofollow,nosnippet,noarchive,noimageindex";
      };
    };
  };
}
