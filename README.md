# ROS Data Types

This repository contains ROS data types in [OMG IDL](https://www.omg.org/spec/IDL)
format. They can be used to build native DDS applications that interoperate
with ROS 2 applications using equivalent interfaces from:
- [common_interfaces](https://github.com/ros2/common_interfaces)
- [rcl_interfaces](https://github.com/ros2/rcl_interfaces.git)
- [unique_identifier_msgs](https://github.com/ros2/unique_identifier_msgs.git)

USEFUL FOR CUSTOMERS THAT DONT INSTALL ROS2


## Branching Strategy

Choose the branch (`rolling`, `lyrical`, or `jazzy`) or release tag that
matches the ROS 2 distribution your DDS application needs to interoperate with.
This includes the data types sources mentioned above.

Following the [ROS 2 branching guidance](https://docs.ros.org/en/rolling/The-ROS2-Project/Contributing/Developer-Guide.html#branches),
shared changes target `rolling` first and are backported where compatible.
Distribution-specific changes can target the corresponding branch directly.

## Building ROS Type Library

The CMake project generates a `RosDataTypes` library containing the
`TypeSupport` and `TypePlugin` classes for the included ROS types.
It requires an RTI Connext DDS installation.

### Configure and Build

Configure the project from a build directory, then build it:

```bash
cd ros-data-types
mkdir build
cd build
cmake ..
cmake --build .
```

The default language is C++11. To select C or traditional C++, set `LANG`
when configuring, for example:

```bash
cmake -DLANG=C++ ..
```

### Install

To install the library and generated headers, configure an installation
prefix and run the install target:

```bash
cmake -DCMAKE_INSTALL_PREFIX=/path/to/installation/directory ..
cmake --build . --target install
```

## Using ROS Data Types in Your Application

You can use the ROS types in your own IDL definitions and link your
application against the generated library.

### Defining a Custom Type

For example, `MyCustomType.idl` includes `JointTrajectory`:

```cpp
// MyCustomType.idl
#include "trajectory_msgs/msg/JointTrajectory.idl"

struct MyCustomType {
    @key short object_id;
    trajectory_msgs::msg::JointTrajectory joint_trajectory;
};
```

### Generate Code for a Custom Type

Run `rtiddsgen`, using the repository root as the IDL include directory:

```bash
rtiddsgen -language C++11 \
    MyCustomType.idl \
    -I/path/to/ros-data-types
```

Choose the language matching your application and library. The IDL include
path is the directory containing `trajectory_msgs/msg/JointTrajectory.idl`;
the build directory contains the generated headers, not the source IDLs.

### Build Your Application

Compile the generated custom-type code into your application and link it
against `RosDataTypes` and the required RTI Connext DDS libraries. 

In addition, a Makefile can add the build directory to its header search path and link the static library:

```make
INCLUDES += -I/path/to/ros-data-types/build
LIBS += /path/to/ros-data-types/build/libRosDataTypes.a
```

Alternatively, use the installed library and headers from your installation
prefix.

### Generate Code Using CMake

You can also use `connextdds_generate_ros_dds_types` from
[`ConnextDdsRosDdsTypes.cmake`](resources/cmake/ConnextDdsRosDdsTypes.cmake).
Add the repository's `resources/cmake` directory to `CMAKE_MODULE_PATH`,
then include the module and call the macro:

```cmake
include(ConnextDdsRosDdsTypes)
connextdds_generate_ros_dds_types(
    LANG C++11
    OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}"
    IDL_FILES "${CMAKE_CURRENT_SOURCE_DIR}/MyCustomType.idl"
    INCLUDE_DIRS "/path/to/ros-data-types"
)
```

The macro populates `generated_file_list` with the generated source and header
paths; add these files to your application target.

## Regenerating ROS Interfaces

To regenerate interfaces for another ROS version or add other ROS 2 types,
place the ROS interface repositories under a new folder and run the script.
Source the ROS environment first. 
Requirement:
- ROS2 desired target version
- `xmllint`



```bash
mkdir third_party
git clone <url> third_party/<repo_name>
bash scripts/generate_idl_from_common_interfaces.sh third_party
```

The script converts `.msg`, `.srv`, and `.action` files, overwrites matching
IDL files, and copies the common CMake template into each output package.
Edit `ignored_packages` in the script to change which packages are skipped.
The script *does not* remove old output files. Remove obsolete generated files
separately if needed.

### Final types

Add `@final` to the project IDL type declarations with:

```bash
bash scripts/make_idl_types_final.sh
```

Run it again after regenerating interfaces, then rebuild the library. It skips
`third_party` and stops on existing extensibility annotations it cannot handle.
Check compatibility with the ROS endpoints before relying on interoperability.

### Duplicate typedefs

[`helper/msg/Helper.idl`](helper/msg/Helper.idl) contains a shared typedef used
to address duplicate definitions in the geometry messages. Regeneration
overwrites the affected generated IDLs, so their references to the helper must
be restored manually. Other duplicate typedefs may also require attention.

After regenerating types, include the helper IDL in files that declare
duplicate types such as `double__36`, and comment out the local declaration:

```idl
#include "helper/msg/Helper.idl"
   ...
    // typedef double double__36[36];
```

Once done you can compile the library as specified above.