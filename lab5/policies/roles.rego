package lab5.roles

import rego.v1

default allow := false

# Role definitions and stream inventory come from Elasticsearch via the Data API.
role := data.elasticsearch.roles[input.role_name]

allow if {
    safe_role(role)
    input.kind == "writer"
    role.cluster == []
    count(role.indices) == 1
    entry := role.indices[0]
    safe_index(entry)
    entry.names == ["logs"]
    entry.privileges == ["create_doc"]
    "logs" in data.elasticsearch.data_streams
}

allow if {
    safe_role(role)
    input.kind == "reader"
    role.cluster == []
    count(role.indices) == 1
    entry := role.indices[0]
    safe_index(entry)
    entry.names == ["logs*"]
    entry.privileges == ["read"]
}

allow if {
    safe_role(role)
    input.kind == "admin"
    role.indices == []
    {p | some p in role.cluster} == {"monitor", "manage"}
}

# Fail closed on unknown role fields and alternative privilege channels.
safe_role(r) if {
    is_object(r)
    is_array(r.cluster)
    is_array(r.indices)
    object.keys(r) - {"cluster", "indices", "applications", "run_as", "metadata", "transient_metadata", "global", "remote_indices", "remote_cluster", "description"} == set()
    object.get(r, "applications", []) == []
    object.get(r, "run_as", []) == []
    object.get(r, "remote_indices", []) == []
    object.get(r, "remote_cluster", []) == []
    object.get(r, "global", {}) == {}
}

safe_index(e) if {
    is_object(e)
    object.keys(e) - {"names", "privileges", "allow_restricted_indices"} == set()
    object.get(e, "allow_restricted_indices", false) == false
}
