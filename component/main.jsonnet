// main template for openshift4-olm
local com = import 'lib/commodore.libjsonnet';
local espejote = import 'lib/espejote.libsonnet';
local kap = import 'lib/kapitan.libjsonnet';
local kube = import 'lib/kube.libjsonnet';
local olm = import 'lib/openshift4-olm.libsonnet';
local inv = kap.inventory();

// The hiera parameters for the component
local params = inv.parameters.openshift4_olm;

local olmConfig = {
  apiVersion: 'operators.coreos.com/v1',
  kind: 'OLMConfig',
  metadata: {
    name: 'cluster',
  },
  spec: params.olmConfig,
};

local patchDisableDefaultSources = [
  espejote.managedResource('disable-default-sources', 'openshift-marketplace') {
    metadata+: {
      annotations+: {
        'syn.tools/description': |||
          Patches the OperatorHub resource to disable all default sources.
        |||,
      },
    },
    spec: {
      triggers: [
        {
          name: 'operatorhub',
          watchResource: {
            apiVersion: 'config.openshift.io/v1',
            kind: 'OperatorHub',
            name: 'cluster',
          },
        },
      ],
      serviceAccountRef: {
        name: 'disable-default-sources',
      },
      template: std.manifestJson({
        apiVersion: 'config.openshift.io/v1',
        kind: 'OperatorHub',
        metadata: {
          name: 'cluster',
        },
        spec: {
          disableAllDefaultSources: true,
        },
      }),
    },
  },
  {
    apiVersion: 'v1',
    kind: 'ServiceAccount',
    metadata: {
      labels: {
        'app.kubernetes.io/name': 'disable-default-sources',
        'managedresource.espejote.io/name': 'disable-default-sources',
      },
      name: 'disable-default-sources',
      namespace: 'openshift-marketplace',
    },
  },
  {
    apiVersion: 'rbac.authorization.k8s.io/v1',
    kind: 'ClusterRole',
    metadata: {
      labels: {
        'app.kubernetes.io/name': 'disable-default-sources',
      },
      name: 'olm:disable-default-sources',
    },
    rules: [
      {
        apiGroups: [ 'config.openshift.io' ],
        resources: [ 'operatorhubs' ],
        verbs: [ '*' ],
      },
    ],
  },
  {
    apiVersion: 'rbac.authorization.k8s.io/v1',
    kind: 'ClusterRoleBinding',
    metadata: {
      labels: {
        'app.kubernetes.io/name': 'disable-default-sources',
      },
      name: 'olm:disable-default-sources',
    },
    roleRef: {
      apiGroup: 'rbac.authorization.k8s.io',
      kind: 'ClusterRole',
      name: 'olm:disable-default-sources',
    },
    subjects: [
      {
        kind: 'ServiceAccount',
        name: 'disable-default-sources',
        namespace: 'openshift-marketplace',
      },
    ],
  },
];

local catalogSources = com.generateResources(params.catalogSources, olm.catalogSource);

// Define outputs below
{
  [if std.length(params.olmConfig) > 0 then '10_olm_config']: espejote.clusterScopedObject('openshift-operator-lifecycle-manager', olmConfig),
  [if std.length(catalogSources) > 0 then '10_catalog_sources']: catalogSources,
  [if params.disableAllDefaultSources then '10_disable_default_sources']: patchDisableDefaultSources,
}
