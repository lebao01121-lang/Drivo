import type { Config } from 'jest';

const config: Config = {
  moduleFileExtensions: ['js', 'json', 'ts'],
  rootDir: '.',
  testRegex: '.*\\.spec\\.ts$',
  transform: {
    '^.+\\.(t|j)s$': ['ts-jest', { tsconfig: 'tsconfig.json' }],
  },
  collectCoverageFrom: [
    'src/common/**/*.ts',
    'src/modules/**/*.ts',
    'src/observability/**/*.ts',
    '!src/modules/**/*.module.ts',
    '!src/observability/**/*.module.ts',
    '!src/main.ts',
    '!src/database/**/*.ts',
  ],
  coverageDirectory: './coverage',
  coverageThreshold: {
    global: {
      statements: 80,
      lines: 80,
      functions: 80,
    },
  },
  testEnvironment: 'node',
};

export default config;
