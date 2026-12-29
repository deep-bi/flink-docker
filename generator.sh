#!/bin/bash -e

export SOURCE_VARIANTS=(ubuntu )

export DEFAULT_SCALA="2.12"
export DEFAULT_JAVA="11"

function generateDockerfile {
    # define variables
    dir=$1
    binary_download_url=$2
    asc_download_url=$3
    gpg_key=$4
    check_gpg=$5
    java_version=$6
    source_variant=$7

    # Update each Temurin release tag and multi-platform index digest together.
    local java_release base_digest
    case "$java_version" in
        8)  java_release="8u514-b01"; base_digest="sha256:39e88709ef8f55a5d0f5440644a8b202df71495da7a8276945cde80a19969e74" ;;
        11) java_release="11.0.33.1_1"; base_digest="sha256:89de345dad2c8d1049b3239536789c510dc0477fb021a4dd78c4a83202b604bb" ;;
        17) java_release="17.0.21.1_2"; base_digest="sha256:5a08413e590b6e5a47435cd77447bd965c76317a627dcc9b8239a43db5bde096" ;;
        21) java_release="21.0.13.1_2"; base_digest="sha256:c49679030e6d840bd2ec87f6f0fe4bef44f788db4b80128c2b09f71563aa1a7f" ;;
        *)  echo "ERROR: no pinned base image digest for Java ${java_version}" >&2; exit 1 ;;
    esac
    from_docker_image="eclipse-temurin:${java_release}-jre-jammy@${base_digest}"

    cp docker-entrypoint.sh "$dir/docker-entrypoint.sh"

    # '&' has special semantics in sed replacement patterns
    escaped_binary_download_url=$(echo "$binary_download_url" | sed 's/&/\\\&/')

    # generate Dockerfile
    sed \
        -e "s,%%BINARY_DOWNLOAD_URL%%,${escaped_binary_download_url}," \
        -e "s,%%ASC_DOWNLOAD_URL%%,$asc_download_url," \
        -e "s/%%GPG_KEY%%/$gpg_key/" \
        -e "s/%%CHECK_GPG%%/${check_gpg}/" \
        -e "s/%%FROM_IMAGE%%/${from_docker_image}/" \
        "Dockerfile-$source_variant.template" > "$dir/Dockerfile"
}

function generateReleaseMetadata {
    dir=$1
    flink_release=$2
    flink_version=$3
    scala_version=$4
    java_version=$5

    # docker image tags:
    java_suffix="-java${java_version}"

    # example "1.2.0-scala_2.11-java11"
    full_tag=${flink_version}-scala_${scala_version}${java_suffix}

    # example "1.2-scala_2.11-java11"
    short_tag=${flink_release}-scala_${scala_version}${java_suffix}

    # example "scala_2.12-java11"
    scala_tag="scala_${scala_version}${java_suffix}"

    tags="$full_tag, $short_tag, $scala_tag"

    if [[ "$java_version" == "$DEFAULT_JAVA" ]]; then
        # example "1.2.0-scala_2.11"
        full_tag=${flink_version}-scala_${scala_version}

        # example "1.2-scala_2.11"
        short_tag=${flink_release}-scala_${scala_version}

        # example "scala_2.12"
        scala_tag="scala_${scala_version}"

        tags="$tags, $full_tag, $short_tag, $scala_tag"
    fi


    if [[ "$scala_version" == "$DEFAULT_SCALA" ]]; then
        # we are generating the image for the latest scala version, add:
        # "1.2.0-java11"
        # "1.2-java11"
        # "java11"
        tags="$tags, ${flink_version}${java_suffix}, ${flink_release}${java_suffix}, java${java_version}"

        if [[ "$java_version" == "$DEFAULT_JAVA" ]]; then
            # we are generating the image for the default java version, add tags w/o java tag:
            # "1.2.0"
            # "1.2"
            # "latest"
            tags="$tags, ${flink_version}, ${flink_release}, latest"
        fi
    fi

    echo "Tags: $tags" >> $dir/release.metadata

    echo "Architectures: amd64,arm64v8" >> $dir/release.metadata
}
