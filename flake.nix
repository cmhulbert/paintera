{
  description = "Paintera – New Era Painting and annotation tool";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  nixConfig = {
    extra-substituters = [ "https://paintera.cachix.org" ];
    extra-trusted-public-keys = [ "paintera.cachix.org-1:aUGNAhlQ6mCuV+YsjPNkaR+LdfHO3PtHtpZitvcK3Nw=" ];
  };

  outputs = { self, nixpkgs }:
    let
      lib = nixpkgs.lib;
      supportedSystems = [ "x86_64-linux" "aarch64-darwin" "x86_64-darwin" ];
      forAllSystems = lib.genAttrs supportedSystems;

      firstMatch = regex: text: builtins.head (builtins.elemAt (builtins.split regex text) 1);

      # Skip the <parent> block so the first <version>, <name>, etc. belong to this project.
      pomXml = builtins.elemAt (builtins.split "</parent>" (builtins.readFile ./pom.xml)) 2;
      pomTag = tag: firstMatch "<${tag}>([^<]*)</${tag}>" pomXml;

      pom = {
        name = pomTag "name";
        artifactId = pomTag "artifactId";
        version = pomTag "version";
        description = pomTag "description";
        url = pomTag "url";
        mainClass = pomTag "main-class";
      };

      mavenVars = {
        "project.name" = pom.name;
        "project.artifactId" = pom.artifactId;
        "project.description" = pom.description;
        "main-class" = pom.mainClass;
      };
      interpolate = builtins.replaceStrings
        (map (k: "\${${k}}") (builtins.attrNames mavenVars))
        (builtins.attrValues mavenVars);

      jpackageProps =
        let
          joined = builtins.replaceStrings [ "\\\n" ] [ " " ] (builtins.readFile ./src/packaging/mvn-jpackage.properties);
          lines = builtins.filter (l: builtins.isString l && builtins.match "[[:space:]]*(#.*)?" l == null) (builtins.split "\n" joined);
          toPair = l: let m = builtins.match "([^=]+)=(.*)" l; in lib.nameValuePair (lib.trim (builtins.elemAt m 0)) (interpolate (builtins.elemAt m 1));
        in
        builtins.listToAttrs (map toPair lines);

      # $APPDIR only exists inside a jpackage app image; native libraries come from runtimeLibs here.
      javaOptions = builtins.filter (o: o != "" && !(lib.hasInfix "$APPDIR" o))
        (lib.splitString " " jpackageProps."jpackage.java-options");

      linuxControl = builtins.readFile ./src/packaging/linux/control;
      longDescription = firstMatch "Description: ([^\n]*)" linuxControl;
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
          jdk = pkgs.zulu25;

          runtimeLibs = lib.makeLibraryPath (
            [ pkgs.c-blosc ]
            ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
              pkgs.gtk3
              pkgs.glib
              pkgs.mesa
              pkgs.libxtst
              pkgs.libxxf86vm
              pkgs.gst_all_1.gstreamer
              pkgs.gst_all_1.gst-plugins-base
            ]
          );

          libPathVar = if pkgs.stdenv.hostPlatform.isDarwin then "DYLD_LIBRARY_PATH" else "LD_LIBRARY_PATH";

          # Maven fetches platform-specific JavaFX classifier JARs, so the
          # local repo contents (and thus mvnHash) differ per OS.
          mvnHashes = {
            x86_64-linux   = "sha256-TN2QN45xUTtP6IloaoKsOD4kHZyQihNVuzdwl7hZ1go=";
            aarch64-darwin = "";  # compute on first aarch64-darwin build
            x86_64-darwin  = "";  # compute on first x86_64-darwin build
          };

          pname = jpackageProps."app.package";
        in
        {
          default = pkgs.maven.buildMavenPackage {
            inherit pname;
            inherit (pom) version;

            src = ./.;

            mvnHash = mvnHashes.${system};
            mvnJdk = jdk;
            doCheck = false;

            nativeBuildInputs = [ pkgs.makeWrapper ];

            installPhase = ''
              runHook preInstall

              mkdir -p $out/lib $out/bin
              cp target/dependency/*.jar $out/lib/

              makeWrapper ${jdk}/bin/java $out/bin/${pname} \
                --prefix ${libPathVar} : "${runtimeLibs}" \
                --add-flags "${lib.concatStringsSep " " javaOptions}" \
                --add-flags "-cp '$out/lib/*'" \
                --add-flags "${pom.mainClass}"

              install -Dm644 img/paintera.svg $out/share/icons/hicolor/scalable/apps/${pname}.svg
              install -Dm644 img/icons/paintera.png $out/share/icons/hicolor/512x512/apps/${pname}.png
            '' + lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''
              mkdir -p $out/share/applications
              substitute src/packaging/linux/Paintera.desktop $out/share/applications/${pname}.desktop \
                --replace-fail APPLICATION_NAME "${jpackageProps."app.name"}" \
                --replace-fail APPLICATION_DESCRIPTION "${pom.description}" \
                --replace-fail APPLICATION_LAUNCHER "$out/bin/${pname}" \
                --replace-fail DEPLOY_BUNDLE_CATEGORY "Graphics;Science;"
            '' + ''
              runHook postInstall
            '';

            meta = {
              inherit (pom) description;
              inherit longDescription;
              homepage = pom.url;
              license = lib.licenses.gpl2Only;
              mainProgram = pname;
              platforms = supportedSystems;
            };
          };
        });

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = lib.getExe self.packages.${system}.default;
        };
      });
    };
}
