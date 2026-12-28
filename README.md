# ROS Data Types

This repository contains ROS data types in [OMG IDL](https://www.omg.org/spec/IDL)
format. They can be used to build native DDS applications that interoperate
with ROS 2 applications using equivalent interfaces from:
- [common_interfaces](https://github.com/ros2/common_interfaces)
- [rcl_interfaces](https://github.com/ros2/rcl_interfaces.git)
- [unique_identifier_msgs](https://github.com/ros2/unique_identifier_msgs.git)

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

## Interoperating with ROS 2

For `lyrical`, use RTI Connext DDS 7.7.0 as the baseline for building and
testing interoperability. Other Connext versions work but may require attention to 
extra details. A successful build alone does not verify data exchange. The endpoints must use the same DDS domain and compatible QoS.

### Topic and type names

ROS 2 uses different names on the DDS wire than in application code. For
example, the ROS 2 topic `/chatter` is `rt/chatter` in DDS, and the
`std_msgs/msg/String` interface uses the DDS type name
`std_msgs::msg::dds_::String_`.

**With Connext 7.7.0 or later, use the IDL as provided.** Use the unmangled
topic name (for example, `chatter`) and apply the
[participant QoS below](#configure-qos-for-ros-2-interoperability) to enable
aliasing and use type-name matching.

For more info, see [configuring aliasing](https://community.rti.com/static/documentation/ros/lyrical/configuring_aliasing.html),
and the [publisher/subscriber walkthrough](https://community.rti.com/static/documentation/ros/lyrical/any_rmw_770plus.html).

**If your Connext version does not support ROS 2 aliasing,** add the `dds_`
module and trailing `_` to the IDL type name before generating code. Review
the topic names in your native Connext application and use the expected ROS 2
DDS prefixes explicitly (for example, `rt/chatter` for the ROS 2 topic
`/chatter`). See the [RTI guide for older Connext versions](https://community.rti.com/static/documentation/ros/lyrical/any_rmw_730less.html).

### Type extensibility

Aliasing fixes names, but it does not change type extensibility. For example,
some RMW implementations can advertise `std_msgs/msg/String` as `FINAL`,
while raw Connext applications generate it as `EXTENSIBLE` from unannotated IDL. 
If DDS compares those type definitions, the endpoints can fail to match even when their names are the same. 

The recommended setup leaves the IDL unchanged and disables the Type Lookup
Service on the native Connext participant.
This increases interoperability and lets Connext match by type name when type definitions are not exchanged.
If you need to keep type lookup enabled, match the extensibility of the target
ROS endpoint in the IDL before generating code. Use `@final` only when the
target type is `FINAL`.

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

### Configure QoS for ROS 2 Interoperability

With Connext 7.7.0 or later, use this `<domain_participant_qos>` in the profile
your native application uses to create its DomainParticipant (for example, in
`USER_QOS_PROFILES.xml`). Merge the settings into the existing participant QoS
if the profile already defines one.

```xml
<domain_participant_qos>
    <property>
        <value>
            <element>
                <name>dds.ros.enable_interoperability</name>
                <value>true</value>
            </element>
        </value>
    </property>
    <discovery_config>
        <enabled_builtin_channels>MASK_NONE</enabled_builtin_channels>
    </discovery_config>
</domain_participant_qos>
```

With aliasing enabled, Connext advertises the ROS 2 DDS names as primary by
default. `MASK_NONE` disables the Type Lookup Service for the entire
participant. Name matching does not verify payload compatibility: use
compatible data layouts and encodings, and verify data exchange.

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

### Optional: Generate final types

The recommended participant QoS does not require adding `@final` after
regeneration. If you keep type lookup enabled and have verified that the
target types are all `FINAL`, you can annotate the project IDL in bulk:

```bash
bash scripts/make_idl_types_final.sh
```

Then rebuild the library. The script skips `third_party` and stops on existing
extensibility annotations it cannot handle. If only some target types are
`FINAL`, annotate those declarations individually instead.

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