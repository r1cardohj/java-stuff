#!/bin/bash

set -e

print_usage() {
    echo "Usage:"
    echo "  maven start --quick [--java-version <version>]"
    echo "  maven start --spring [--java-version <version>]"
    echo "  maven run"
}

# Check if mvn is available
if ! command -v mvn &> /dev/null; then
    echo "Error: Maven (mvn) is not installed or not in PATH."
    exit 1
fi

detect_java_version() {
    if ! command -v java &> /dev/null; then
        echo ""
        return
    fi
    local version_output
    version_output=$(java -version 2>&1)
    local version
    version=$(echo "$version_output" | grep -oE '"[0-9]+(\.[0-9]+)*[^"]*"' | head -1 | tr -d '"')
    if [ -z "$version" ]; then
        version=$(echo "$version_output" | grep -oE 'version ["]?[0-9]+(\.[0-9]+)*' | head -1 | grep -oE '[0-9]+(\.[0-9]+)*')
    fi
    if [ -z "$version" ]; then
        echo ""
        return
    fi
    if [[ "$version" == 1.* ]]; then
        echo "$version" | cut -d. -f2
    else
        echo "$version" | cut -d. -f1
    fi
}

# Determine maven command (prefer wrapper)
resolve_mvn_cmd() {
    if [ -x "./mvnw" ]; then
        echo "./mvnw"
    else
        echo "mvn"
    fi
}

# Parse arguments
CMD=""
MODE=""
JAVA_VERSION=""

if [ $# -lt 1 ]; then
    print_usage
    exit 1
fi

CMD="$1"

case "$CMD" in
    start)
        if [ $# -lt 2 ]; then
            print_usage
            exit 1
        fi
        MODE="$2"
        case "$MODE" in
            --quick|--spring)
                ;;
            *)
                print_usage
                exit 1
                ;;
        esac
        if [ $# -ge 4 ] && [ "$3" == "--java-version" ]; then
            JAVA_VERSION="$4"
        elif [ "$3" == "--java-version" ]; then
            echo "Error: --java-version requires a value."
            exit 1
        fi
        ;;
    run)
        if [ $# -gt 1 ]; then
            print_usage
            exit 1
        fi
        ;;
    *)
        print_usage
        exit 1
        ;;
esac

# Auto-detect Java version if not specified
if [ "$CMD" == "start" ] && [ -z "$JAVA_VERSION" ]; then
    JAVA_VERSION=$(detect_java_version)
    if [ -z "$JAVA_VERSION" ]; then
        echo "Warning: Could not auto-detect Java version, defaulting to 17."
        JAVA_VERSION="17"
    else
        echo "Detected Java version: $JAVA_VERSION"
    fi
fi

# Helper function: update maven.compiler.source/target in pom.xml
update_pom_java_version() {
    local pom_file="$1"
    if [ -f "$pom_file" ]; then
        sed -i.bak \
            -e "s|<maven.compiler.source>.*</maven.compiler.source>|<maven.compiler.source>$JAVA_VERSION</maven.compiler.source>|g" \
            -e "s|<maven.compiler.target>.*</maven.compiler.target>|<maven.compiler.target>$JAVA_VERSION</maven.compiler.target>|g" \
            "$pom_file"
        rm -f "${pom_file}.bak"
    fi
}

# Helper function: infer fully-qualified class name from file path
infer_class_name() {
    local file="$1"
    local class="${file#src/main/java/}"
    class="${class%.java}"
    class="${class//\//.}"
    echo "$class"
}

if [ "$CMD" == "start" ]; then
    # Interactive input
    read -rp "input your groupId(com.example): " groupId
    read -rp "input your artifactId(my-first-app): " artifactId

    # Set defaults if empty
    [ -z "$groupId" ] && groupId="com.example"
    [ -z "$artifactId" ] && artifactId="my-first-app"

    packageName="$groupId"

    if [ "$MODE" == "--quick" ]; then
        mvn archetype:generate \
            -DgroupId="$groupId" \
            -DartifactId="$artifactId" \
            -DarchetypeArtifactId=maven-archetype-quickstart \
            -DarchetypeVersion=1.4 \
            -DinteractiveMode=false

        update_pom_java_version "$artifactId/pom.xml"

        echo "Adding Maven Wrapper ..."
        (cd "$artifactId" && mvn wrapper:wrapper)

        echo ""
        echo "Quick Maven project '$artifactId' created successfully."

    elif [ "$MODE" == "--spring" ]; then
        if ! command -v curl &> /dev/null; then
            echo "Error: curl is required to create Spring Boot project."
            exit 1
        fi

        if ! command -v unzip &> /dev/null; then
            echo "Error: unzip is required to create Spring Boot project."
            exit 1
        fi

        # Fetch latest Spring Boot versions
        boot_version_3=""
        boot_version_4=""
        if command -v curl &> /dev/null; then
            versions=$(curl -s "https://start.spring.io/metadata/client" 2>/dev/null | grep -oE '"id":"[0-9]+\.[0-9]+\.[0-9]+\.RELEASE"' | sed 's/"id":"//g; s/"//g' | sort -V)
            boot_version_3=$(echo "$versions" | grep '^3\.' | tail -1)
            boot_version_4=$(echo "$versions" | grep '^4\.' | tail -1)
        fi

        [ -z "$boot_version_3" ] && boot_version_3="3.5.14.RELEASE"
        [ -z "$boot_version_4" ] && boot_version_4="4.0.6.RELEASE"

        # Spring Boot version selection
        echo ""
        echo "Select Spring Boot version:"
        echo "  [1] Spring Boot 3 ($boot_version_3)"
        echo "  [2] Spring Boot 4 ($boot_version_4) - default"
        read -rp "input your choice [1/2]: " boot_choice

        selected_boot_version="$boot_version_4"
        if [ "$boot_choice" == "1" ] || [[ "$boot_choice" == [3] ]]; then
            selected_boot_version="$boot_version_3"
        fi

        # Remove .RELEASE suffix if present (start.spring.io may not strip it for some 3.x versions)
        selected_boot_version="${selected_boot_version%.RELEASE}"

        echo "Using Spring Boot $selected_boot_version"

        # Dependency selection
        deps_keys=(web lombok mybatis data-jpa mysql redis security thymeleaf)
        deps_labels=("Spring Web" "Lombok" "MyBatis" "Spring Data JPA" "MySQL Driver" "Spring Data Redis" "Spring Security" "Thymeleaf")
        deps_descs=("RESTful APIs / Web apps" "Reduce boilerplate code" "SQL persistence framework" "ORM data access" "MySQL database driver" "Redis data access" "Authentication / Authorization" "Server-side HTML templates")
        selected_deps=()

        echo ""
        echo "Select dependencies (press Enter for N / type y to include):"
        for i in "${!deps_keys[@]}"; do
            printf "  %-18s - %s [y/N]: " "${deps_labels[$i]}" "${deps_descs[$i]}"
            read -r ans
            if [[ "$ans" == [Yy]* ]]; then
                selected_deps+=("${deps_keys[$i]}")
            fi
        done

        dependencies_str=""
        if [ ${#selected_deps[@]} -gt 0 ]; then
            dependencies_str=$(IFS=,; echo "${selected_deps[*]}")
            echo "Selected: $dependencies_str"
        fi

        echo ""
        echo "Generating Spring Boot project from start.spring.io ..."

        curl_args=(
            -sL "https://start.spring.io/starter.zip"
            -d "type=maven-project"
            -d "language=java"
            -d "bootVersion=$selected_boot_version"
            -d "groupId=$groupId"
            -d "artifactId=$artifactId"
            -d "name=$artifactId"
            -d "packageName=$packageName"
            -d "packaging=jar"
            -d "javaVersion=$JAVA_VERSION"
        )

        if [ -n "$dependencies_str" ]; then
            curl_args+=(-d "dependencies=$dependencies_str")
        fi

        curl_args+=(-o "${artifactId}.zip")

        curl "${curl_args[@]}"

        unzip -q "${artifactId}.zip" -d "$artifactId"
        rm "${artifactId}.zip"

        echo ""
        echo "Spring Boot project '$artifactId' created successfully."
    fi

elif [ "$CMD" == "run" ]; then
    if [ ! -f "pom.xml" ]; then
        echo "Error: No pom.xml found in current directory."
        exit 1
    fi

    MVN_CMD=$(resolve_mvn_cmd)

    # Check if Spring Boot project
    if grep -q "spring-boot" pom.xml 2>/dev/null; then
        echo "Running Spring Boot project ..."
        $MVN_CMD spring-boot:run
    else
        # Search for main method in src/main/java
        if [ ! -d "src/main/java" ]; then
            echo "Error: src/main/java directory not found."
            exit 1
        fi

        main_files=()
        while IFS= read -r file; do
            main_files+=("$file")
        done < <(find src/main/java -name "*.java" -exec grep -l "public static void main" {} + 2>/dev/null)

        count=${#main_files[@]}

        if [ "$count" -eq 0 ]; then
            echo "Error: No main method found in src/main/java."
            exit 1
        fi

        selected_class=""

        if [ "$count" -eq 1 ]; then
            selected_class=$(infer_class_name "${main_files[0]}")
            echo "Found main class: $selected_class"
        else
            echo "Multiple main classes found:"
            for i in "${!main_files[@]}"; do
                cls=$(infer_class_name "${main_files[$i]}")
                echo "  $((i+1)). $cls"
            done
            read -rp "Select one to run (1-$count): " choice
            if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "$count" ]; then
                echo "Error: Invalid selection."
                exit 1
            fi
            selected_class=$(infer_class_name "${main_files[$((choice-1))]}")
        fi

        echo "Running $selected_class ..."
        $MVN_CMD compile exec:java -Dexec.mainClass="$selected_class"
    fi
fi
