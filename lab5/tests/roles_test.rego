package lab5.roles_test

import rego.v1
import data.lab5.roles.allow

mock := {"roles": {c.name: c.role | some c in data.cases}, "data_streams": ["logs", "other"]}

matches(name) if {
    some c in data.cases
    c.name == name
    actual := allow with data.elasticsearch as mock with input as {"role_name": c.name, "kind": c.kind}
    actual == c.expected
}

test_writer_ok if { matches("writer_ok") }

test_writer_read if { matches("writer_read") }

test_writer_cluster if { matches("writer_cluster") }

test_writer_other_stream if { matches("writer_other_stream") }

test_writer_wildcard if { matches("writer_wildcard") }

test_writer_broad_write if { matches("writer_broad_write") }

test_reader_ok if { matches("reader_ok") }

test_reader_write if { matches("reader_write") }

test_reader_all_indices if { matches("reader_all_indices") }

test_reader_cluster if { matches("reader_cluster") }

test_reader_second_index if { matches("reader_second_index") }

test_admin_ok if { matches("admin_ok") }

test_admin_index_read if { matches("admin_index_read") }

test_admin_all if { matches("admin_all") }

test_admin_impersonate if { matches("admin_impersonate") }

test_admin_security if { matches("admin_security") }

test_writer_no_real_stream if {
    not allow with data.elasticsearch as {"roles": mock.roles, "data_streams": ["other"]} with input as {"role_name": "writer_ok", "kind": "writer"}
}

test_unknown_role if {
    not allow with data.elasticsearch as mock with input as {"role_name": "missing", "kind": "writer"}
}

test_unknown_kind if {
    not allow with data.elasticsearch as mock with input as {"role_name": "writer_ok", "kind": "unknown"}
}

test_writer_missing_cluster if {
    not allow with data.elasticsearch as {"roles": {"bad": {"indices": [{"names": ["logs"], "privileges": ["create_doc"]}]}}, "data_streams": ["logs"]} with input as {"role_name": "bad", "kind": "writer"}
}

test_admin_remote_access if {
    bad := object.union(mock.roles.admin_ok, {"remote_indices": [{"names": ["*"], "privileges": ["read"], "clusters": ["*"]}]})
    not allow with data.elasticsearch as {"roles": {"bad": bad}, "data_streams": ["logs"]} with input as {"role_name": "bad", "kind": "admin"}
}
