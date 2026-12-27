'use strict'

const { homedir } = require('node:os')
const { join } = require('node:path')

try {
  module.exports = require('playwright')
} catch (error) {
  if (error.code !== 'MODULE_NOT_FOUND' || !error.message.startsWith("Cannot find module 'playwright'")) throw error

  const modules = join(homedir(), '.cache', 'codex-runtimes', 'codex-primary-runtime', 'dependencies', 'node', 'node_modules')
  module.exports = require(require.resolve('playwright', { paths: [modules] }))
}
